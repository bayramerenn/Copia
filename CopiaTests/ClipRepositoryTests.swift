import Foundation
import GRDB
import XCTest
@testable import Copia

/// Tests for `ClipRepository`: deduplication, retention pruning, clearing
/// history, blob and thumbnail cleanup, boards and ordering. Uses an in-memory
/// database; blobs are written to the isolated support folder.
final class ClipRepositoryTests: IsolatedTestCase {
    /// The repository under test, over a fresh in-memory database.
    private var repository: ClipRepository!

    /// Creates a fresh repository for each test.
    /// - Throws: A database error, or an isolation error from the base class.
    override func setUpWithError() throws {
        try super.setUpWithError()
        repository = ClipRepository(queue: try TestSupport.makeMigratedQueue())
    }

    /// Returns all stored items ordered by creation.
    /// - Returns: The items.
    /// - Throws: A database error if the read fails.
    private func allItems() throws -> [ClipItem] {
        try repository.fetchAllForBackup().items
    }

    /// Writes an image blob with its thumbnail to the isolated blobs folder.
    /// - Returns: The blob's relative path and the absolute URLs of the blob and thumbnail.
    /// - Throws: A file error if the blob cannot be written.
    private func makeImageBlob() throws -> (path: String, blob: URL, thumbnail: URL) {
        let png = TestSupport.makePNG(width: 32, height: 16)
        let path = try BlobStore().save(png, fileExtension: "png")
        XCTAssertTrue(ThumbnailStore.write(fromImageData: png, forBlobPath: path))
        let blob = try XCTUnwrap(BlobStore.absoluteURL(for: path))
        let thumbnail = try XCTUnwrap(BlobStore.absoluteURL(for: ThumbnailStore.thumbnailPath(forBlobPath: path)))
        XCTAssertTrue(FileManager.default.fileExists(atPath: blob.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: thumbnail.path))
        return (path, blob, thumbnail)
    }

    /// Copying the same content again bumps `lastUsedAt` of the most recent item
    /// instead of adding a row; the duplicate's own blob file is deleted.
    /// - Throws: A database or file error.
    func testDuplicateOfMostRecentItemBumpsLastUsed() throws {
        let first = Date(timeIntervalSince1970: 1_000)
        let later = Date(timeIntervalSince1970: 2_000)
        let original = try makeImageBlob()
        let duplicate = try makeImageBlob()
        try repository.insert(TestSupport.makeItem(id: "a", kind: .image, text: nil, hash: "same",
                                                   blobPath: original.path, createdAt: first))
        try repository.insert(TestSupport.makeItem(id: "b", kind: .image, text: nil, hash: "same",
                                                   blobPath: duplicate.path, createdAt: later))

        let items = try allItems()
        XCTAssertEqual(items.map(\.id), ["a"])
        XCTAssertEqual(items[0].lastUsedAt.timeIntervalSince1970, later.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(items[0].createdAt.timeIntervalSince1970, first.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertTrue(FileManager.default.fileExists(atPath: original.blob.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: duplicate.blob.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: duplicate.thumbnail.path))
    }

    /// Deduplication only compares with the most recently used item: the same
    /// content after something else is stored again.
    /// - Throws: A database error.
    func testDeduplicationOnlyChecksMostRecentItem() throws {
        try repository.insert(TestSupport.makeItem(id: "a", text: "x", createdAt: Date(timeIntervalSince1970: 1)))
        try repository.insert(TestSupport.makeItem(id: "b", text: "y", createdAt: Date(timeIntervalSince1970: 2)))
        try repository.insert(TestSupport.makeItem(id: "c", text: "x", createdAt: Date(timeIntervalSince1970: 3)))
        XCTAssertEqual(try allItems().map(\.id), ["a", "b", "c"])
    }

    /// Pruning removes only old items that are neither pinned nor on a board, and
    /// deletes their blobs; "forever" (`nil`) prunes nothing.
    /// - Throws: A database or file error.
    @MainActor
    func testPruneKeepsPinnedBoardAndRecentItems() throws {
        let board = try repository.createBoard(name: "Keep", colorHex: "4DC766")
        let old = Date().addingTimeInterval(-10 * 24 * 60 * 60)
        let image = try makeImageBlob()
        try repository.insertRestored(item: TestSupport.makeItem(id: "old", text: "o1", createdAt: old))
        try repository.insertRestored(item: TestSupport.makeItem(id: "old-image", kind: .image, text: nil,
                                                                 blobPath: image.path, createdAt: old))
        try repository.insertRestored(item: TestSupport.makeItem(id: "old-pinned", text: "o2", isPinned: true, createdAt: old))
        try repository.insertRestored(item: TestSupport.makeItem(id: "old-board", text: "o3", boardId: board.id, createdAt: old))
        try repository.insertRestored(item: TestSupport.makeItem(id: "recent", text: "r",
                                                                 createdAt: Date().addingTimeInterval(-60)))

        try repository.prune(olderThan: HistoryRetention.forever.maxAge)
        XCTAssertEqual(try allItems().count, 5)

        try repository.prune(olderThan: HistoryRetention.month.maxAge)
        XCTAssertEqual(try allItems().count, 5, "Ten days is within a month")

        try repository.prune(olderThan: HistoryRetention.week.maxAge)
        XCTAssertEqual(Set(try allItems().map(\.id)), ["old-pinned", "old-board", "recent"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: image.blob.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: image.thumbnail.path))

        try repository.prune(olderThan: HistoryRetention.day.maxAge)
        XCTAssertEqual(Set(try allItems().map(\.id)), ["old-pinned", "old-board", "recent"])
    }

    /// The retention options map to the expected maximum ages.
    @MainActor
    func testHistoryRetentionMaxAges() {
        let day: TimeInterval = 24 * 60 * 60
        XCTAssertEqual(HistoryRetention.day.maxAge, day)
        XCTAssertEqual(HistoryRetention.week.maxAge, 7 * day)
        XCTAssertEqual(HistoryRetention.month.maxAge, 30 * day)
        XCTAssertEqual(HistoryRetention.year.maxAge, 365 * day)
        XCTAssertNil(HistoryRetention.forever.maxAge)
    }

    /// Clearing history keeps pinned items and items on boards (and boards
    /// themselves) unless asked to remove everything; blobs of removed items go.
    /// - Throws: A database or file error.
    func testDeleteAllKeepsPinnedAndBoardItemsUnlessIncludingKept() throws {
        let board = try repository.createBoard(name: "B", colorHex: "F2762E")
        let image = try makeImageBlob()
        try repository.insertRestored(item: TestSupport.makeItem(id: "plain", text: "p"))
        try repository.insertRestored(item: TestSupport.makeItem(id: "image", kind: .image, text: nil, blobPath: image.path))
        try repository.insertRestored(item: TestSupport.makeItem(id: "pinned", text: "q", isPinned: true))
        try repository.insertRestored(item: TestSupport.makeItem(id: "boarded", text: "r", boardId: board.id))

        try repository.deleteAll(includingKept: false)
        XCTAssertEqual(Set(try allItems().map(\.id)), ["pinned", "boarded"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: image.blob.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: image.thumbnail.path))

        try repository.deleteAll(includingKept: true)
        XCTAssertEqual(try allItems().count, 0)
        XCTAssertEqual(try repository.fetchBoards().map(\.id), [board.id])
    }

    /// Deleting an item removes its row, its blob file and the blob's thumbnail,
    /// and leaves other items' files alone.
    /// - Throws: A database or file error.
    func testDeleteRemovesBlobAndThumbnail() throws {
        let doomed = try makeImageBlob()
        let survivor = try makeImageBlob()
        let item = TestSupport.makeItem(id: "img", kind: .image, text: nil, blobPath: doomed.path)
        try repository.insertRestored(item: item)
        try repository.insertRestored(item: TestSupport.makeItem(id: "other", kind: .image, text: nil,
                                                                 blobPath: survivor.path))

        try repository.delete(item)

        XCTAssertEqual(try allItems().map(\.id), ["other"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: doomed.blob.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: doomed.thumbnail.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: survivor.blob.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: survivor.thumbnail.path))
    }

    /// Editing text replaces the content and hash, turns rich text into plain
    /// text, and deletes the old RTF blob.
    /// - Throws: A database or file error.
    func testUpdateTextReplacesContentAndDropsOldBlob() throws {
        let rtfPath = try BlobStore().save(Data("{\\rtf1 old}".utf8), fileExtension: "rtf")
        let rtfURL = try XCTUnwrap(BlobStore.absoluteURL(for: rtfPath))
        try repository.insertRestored(item: TestSupport.makeItem(id: "r", kind: .rich, text: "old", blobPath: rtfPath))

        try repository.updateText(itemId: "r", newText: "  new text  ")

        let item = try XCTUnwrap(allItems().first)
        XCTAssertEqual(item.kind, .text)
        XCTAssertEqual(item.textContent, "  new text  ")
        XCTAssertEqual(item.previewText, "new text")
        XCTAssertNil(item.blobPath)
        XCTAssertNotEqual(item.contentHash, "hash:old")
        XCTAssertFalse(FileManager.default.fileExists(atPath: rtfURL.path))
    }

    /// New boards go to the end, a new order is stored, and deleting a board
    /// keeps its items but clears their assignment.
    /// - Throws: A database error.
    func testBoardOrderingAndDeletion() throws {
        let a = try repository.createBoard(name: "A", colorHex: "E14C4C")
        let b = try repository.createBoard(name: "B", colorHex: "F2762E", isSecure: true)
        let c = try repository.createBoard(name: "C", colorHex: "F2B01B")
        XCTAssertEqual(try repository.fetchBoards().map(\.id), [a.id, b.id, c.id])
        XCTAssertEqual(try repository.fetchBoards().map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(try repository.fetchBoards()[1].isSecure, true)

        try repository.reorderBoards(ids: [c.id, a.id, b.id])
        XCTAssertEqual(try repository.fetchBoards().map(\.id), [c.id, a.id, b.id])

        try repository.updateBoard(id: a.id, name: "A2", colorHex: "000000", isSecure: true)
        let updated = try XCTUnwrap(repository.fetchBoards().first { $0.id == a.id })
        XCTAssertEqual(updated.name, "A2")
        XCTAssertTrue(updated.isSecure)

        try repository.insertRestored(item: TestSupport.makeItem(id: "i", text: "t"))
        try repository.assign(itemId: "i", toBoard: a.id)
        XCTAssertEqual(try repository.fetchRecent(limit: 10, boardId: a.id).map(\.id), ["i"])
        try repository.deleteBoard(id: a.id)
        XCTAssertEqual(try repository.fetchBoards().map(\.id), [c.id, b.id])
        XCTAssertNil(try allItems().first?.boardId)
        let next = try repository.createBoard(name: "D", colorHex: "4DC766")
        XCTAssertEqual(next.sortOrder, 3, "New boards go after the highest existing position")
    }

    /// The recent list shows pinned items first, then by last use; filters, paging
    /// and counts agree; titles are trimmed and blank titles cleared.
    /// - Throws: A database error.
    func testFetchRecentOrderingFiltersAndPaging() throws {
        let base = Date(timeIntervalSince1970: 10_000)
        try repository.insertRestored(item: TestSupport.makeItem(id: "t1", text: "a", appId: "app.one",
                                                                 createdAt: base))
        try repository.insertRestored(item: TestSupport.makeItem(id: "u1", kind: .url, text: "https://x",
                                                                 appId: "app.two",
                                                                 createdAt: base.addingTimeInterval(10)))
        try repository.insertRestored(item: TestSupport.makeItem(id: "p1", text: "pinned", appId: "app.one",
                                                                 isPinned: true, createdAt: base.addingTimeInterval(-50)))
        try repository.insertRestored(item: TestSupport.makeItem(id: "t2", text: "b", appId: "app.two",
                                                                 createdAt: base.addingTimeInterval(20)))

        XCTAssertEqual(try repository.fetchRecent(limit: 10).map(\.id), ["p1", "t2", "u1", "t1"])
        XCTAssertEqual(try repository.fetchRecent(limit: 2, offset: 2).map(\.id), ["u1", "t1"])
        XCTAssertEqual(try repository.countRecent(), 4)
        XCTAssertEqual(try repository.fetchRecent(limit: 10, kinds: [.url]).map(\.id), ["u1"])
        XCTAssertEqual(try repository.fetchRecent(limit: 10, appIds: ["app.one"]).map(\.id), ["p1", "t1"])
        XCTAssertEqual(try repository.countRecent(kinds: [.text], appIds: ["app.two"]), 1)
        XCTAssertEqual(try repository.distinctKinds(), [.text, .url])
        XCTAssertEqual(Set(try repository.distinctApps().map(\.bundleId)), ["app.one", "app.two"])

        try repository.touch(id: "t1")
        XCTAssertEqual(try repository.fetchRecent(limit: 10).map(\.id), ["p1", "t1", "t2", "u1"])

        try repository.setPinned(itemId: "p1", isPinned: false)
        XCTAssertEqual(try repository.fetchRecent(limit: 1).map(\.id), ["t1"])

        try repository.setTitle(itemId: "t2", title: "  Server  ")
        try repository.setTitle(itemId: "u1", title: "   ")
        let byId = Dictionary(uniqueKeysWithValues: try allItems().map { ($0.id, $0) })
        XCTAssertEqual(byId["t2"]?.title, "Server")
        XCTAssertNil(byId["u1"]?.title)
    }
}
