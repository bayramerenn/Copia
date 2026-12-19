import CryptoKit
import Foundation
import GRDB
import XCTest
@testable import Copia

/// Tests for `BackupService.restore(from:password:)` into an in-memory repository.
/// Only unlocked items without escrow copies are restored, so neither the vault
/// (Secure Enclave) nor the keychain is used; blobs go to the isolated support folder.
final class BackupRestoreTests: IsolatedTestCase {
    /// The backup password used by the tests.
    private let password = "restore-password"
    /// Temporary folder holding the backup files written by a test.
    private var workDirectory: URL!

    /// Creates the temporary folder for backup files.
    /// - Throws: A file error, or an isolation error from the base class.
    override func setUpWithError() throws {
        try super.setUpWithError()
        workDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CopiaTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: workDirectory, withIntermediateDirectories: true)
    }

    /// Deletes the temporary folder.
    /// - Throws: A file error, or a cleanup error from the base class.
    override func tearDownWithError() throws {
        if let workDirectory { try? FileManager.default.removeItem(at: workDirectory) }
        try super.tearDownWithError()
    }

    /// Builds a plaintext backup item.
    /// - Parameters:
    ///   - id: The item id.
    ///   - kind: The content kind.
    ///   - text: The text content.
    ///   - boardId: The board reference, if any.
    ///   - blobData: Inline blob bytes, if any.
    ///   - blobExtension: The blob's extension, if any.
    /// - Returns: The backup item.
    private func backupItem(id: String, kind: ClipKind = .text, text: String?, boardId: String? = nil,
                            blobData: Data? = nil, blobExtension: String? = nil) -> BackupItem {
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        return BackupItem(id: id, kind: kind, textContent: text, previewText: text,
                          sourceAppId: "com.example.app", sourceAppName: "Example",
                          contentHash: "stale-hash", isPinned: id == "pinned",
                          createdAt: date, lastUsedAt: date, boardId: boardId, title: "Title \(id)",
                          isLocked: false, blobData: blobData, blobExtension: blobExtension, escrow: nil)
    }

    /// Encrypts a payload into a backup file in the work folder, as `backup` would.
    /// - Parameter payload: The payload to write.
    /// - Returns: The file URL.
    /// - Throws: An encoding, encryption or file error.
    private func writeBackup(_ payload: BackupPayload) throws -> URL {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        let url = workDirectory.appendingPathComponent("Copia-20261220-120000.copiabackup")
        try BackupService.encrypt(encoder.encode(payload), password: password).write(to: url)
        return url
    }

    /// Creates a service over a fresh in-memory repository.
    /// - Returns: The service and its repository.
    /// - Throws: A database error, or an error locating the isolated support folder.
    private func makeService() throws -> (BackupService, ClipRepository) {
        let repository = ClipRepository(queue: try TestSupport.makeMigratedQueue())
        return (BackupService(repository: repository, vault: try SecureVault()), repository)
    }

    /// Restoring inserts boards and items, writes blob files, recomputes content
    /// hashes, clears references to unknown boards and skips ids that already exist.
    /// - Throws: An error if the restore fails.
    func testRestoreMergesAndSkipsExistingRecords() throws {
        let (service, repository) = try makeService()
        let existingBoard = try repository.createBoard(name: "Existing", colorHex: "E14C4C")
        try repository.insertRestored(item: TestSupport.makeItem(id: "dup", text: "kept as is"))

        let png = TestSupport.makePNG(width: 4, height: 4)
        let newBoard = Board(id: "board-new", name: "Work", colorHex: "3F84F2",
                             createdAt: Date(timeIntervalSince1970: 1_750_000_000), sortOrder: 1)
        let existingCopy = Board(id: existingBoard.id, name: "Renamed in backup", colorHex: "000000",
                                 createdAt: existingBoard.createdAt)
        let payload = BackupPayload(createdAt: Date(), boards: [existingCopy, newBoard], items: [
            backupItem(id: "dup", text: "from backup"),
            backupItem(id: "pinned", text: "hello world", boardId: "board-new"),
            backupItem(id: "image", kind: .image, text: nil, blobData: png, blobExtension: "png"),
            backupItem(id: "orphan", text: "lost board", boardId: "missing-board"),
        ])
        let summary = try service.restore(from: writeBackup(payload), password: password)

        XCTAssertEqual(summary.boards, 1)
        XCTAssertEqual(summary.items, 3)
        XCTAssertEqual(summary.skipped, 2)

        let boards = try repository.fetchBoards()
        XCTAssertEqual(Set(boards.map(\.id)), [existingBoard.id, "board-new"])
        XCTAssertEqual(boards.first { $0.id == existingBoard.id }?.name, "Existing")

        let items = try repository.fetchAllForBackup().items
        let byId = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        XCTAssertEqual(byId["dup"]?.textContent, "kept as is")

        let pinned = try XCTUnwrap(byId["pinned"])
        XCTAssertTrue(pinned.isPinned)
        XCTAssertEqual(pinned.boardId, "board-new")
        XCTAssertEqual(pinned.title, "Title pinned")
        XCTAssertFalse(pinned.isLocked)
        let expectedHash = SHA256.hash(data: Data("hello world".utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(pinned.contentHash, expectedHash)
        XCTAssertEqual(pinned.createdAt.timeIntervalSince1970, 1_750_000_000, accuracy: 0.001)

        XCTAssertNil(byId["orphan"]?.boardId, "A reference to a board that does not exist is cleared")

        let image = try XCTUnwrap(byId["image"])
        let blobPath = try XCTUnwrap(image.blobPath)
        XCTAssertTrue(blobPath.hasPrefix("blobs/") && blobPath.hasSuffix(".png"))
        let blobURL = try XCTUnwrap(BlobStore.absoluteURL(for: blobPath))
        XCTAssertEqual(try Data(contentsOf: blobURL), png)
        XCTAssertTrue(blobURL.path.hasPrefix(try TestSupport.isolatedSupportDirectory().path))
        let pngHash = SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(image.contentHash, pngHash)

        // Restoring the same file again adds nothing.
        let again = try service.restore(from: writeBackup(payload), password: password)
        XCTAssertEqual(again.boards, 0)
        XCTAssertEqual(again.items, 0)
        XCTAssertEqual(again.skipped, 6)
    }

    /// A wrong password, an unknown payload version and an undecodable payload
    /// fail without inserting anything.
    /// - Throws: An error if a setup step fails.
    func testRestoreRejectsBadFiles() throws {
        let (service, repository) = try makeService()
        let valid = try writeBackup(BackupPayload(createdAt: Date(), boards: [],
                                                  items: [backupItem(id: "a", text: "a")]))
        XCTAssertThrowsError(try service.restore(from: valid, password: "wrong")) {
            XCTAssertEqual($0 as? BackupError, .wrongPassword)
        }

        let future = try writeBackup(BackupPayload(version: 99, createdAt: Date(), boards: [],
                                                   items: [backupItem(id: "b", text: "b")]))
        XCTAssertThrowsError(try service.restore(from: future, password: password)) {
            XCTAssertEqual($0 as? BackupError, .malformedFile)
        }

        let garbageURL = workDirectory.appendingPathComponent("garbage.copiabackup")
        try BackupService.encrypt(Data("not json".utf8), password: password).write(to: garbageURL)
        XCTAssertThrowsError(try service.restore(from: garbageURL, password: password)) {
            XCTAssertEqual($0 as? BackupError, .malformedFile)
        }

        // Escrow copies without the wrapped escrow key cannot be opened.
        var lockedItem = backupItem(id: "locked", text: nil)
        lockedItem.isLocked = true
        lockedItem.escrow = Data([1, 2, 3])
        let missingKey = try writeBackup(BackupPayload(createdAt: Date(), boards: [], items: [lockedItem]))
        XCTAssertThrowsError(try service.restore(from: missingKey, password: password)) {
            XCTAssertEqual($0 as? BackupError, .malformedFile)
        }

        XCTAssertEqual(try repository.fetchAllForBackup().items.count, 0)
    }
}
