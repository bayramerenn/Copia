import CoreGraphics
import Darwin
import Foundation
import GRDB
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import Copia

/// Errors raised when the test process is not isolated from the user's real data.
enum TestIsolationError: Error, CustomStringConvertible {
    /// `CFFIXED_USER_HOME` is missing or not an absolute path.
    case fixedHomeMissing(String?)
    /// Application Support resolves to a folder outside the fixed test home.
    case notRedirected(String)

    /// A readable explanation of the isolation failure.
    var description: String {
        switch self {
        case .fixedHomeMissing(let value):
            return "CFFIXED_USER_HOME must be set to an absolute path by the scheme's Test action (got \(value ?? "nil"))."
        case .notRedirected(let path):
            return "Application Support resolves to \(path), outside the test home; refusing to touch it."
        }
    }
}

/// Shared helpers for the Copia unit tests: isolation from real data, in-memory
/// databases, item factories and image fixtures.
enum TestSupport {
    /// The user's real home folder, read from the password database so that
    /// `CFFIXED_USER_HOME` cannot hide it.
    static var realHomeDirectory: String {
        guard let entry = getpwuid(getuid()), let dir = entry.pointee.pw_dir else { return "/Users" }
        return String(cString: dir)
    }

    /// Verifies that Application Support (and so `AppDatabase.supportDirectory()`,
    /// `BlobStore` and `ThumbnailStore`) resolves inside the temporary home set by
    /// the scheme (`CFFIXED_USER_HOME`), never to the real Application Support folder.
    /// Nothing is created or written before this check passes.
    /// - Returns: The isolated `Copia` support folder (not created yet).
    /// - Throws: `TestIsolationError` if the test process is not isolated, or a file
    ///   error if the Application Support folder cannot be resolved.
    static func isolatedSupportDirectory() throws -> URL {
        let fixedHome = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"]
        guard let fixedHome, fixedHome.hasPrefix("/"), !fixedHome.contains("$(") else {
            throw TestIsolationError.fixedHomeMissing(fixedHome)
        }
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: false)
        let resolved = base.standardizedFileURL.resolvingSymlinksInPath().path
        let home = URL(fileURLWithPath: fixedHome).standardizedFileURL.resolvingSymlinksInPath().path
        // The test home may itself live under the real home (DerivedData), so the
        // check is against the real Application Support folder, not the real home.
        let realSupport = URL(fileURLWithPath: realHomeDirectory)
            .appendingPathComponent("Library/Application Support")
            .standardizedFileURL.resolvingSymlinksInPath().path
        guard resolved.hasPrefix(home + "/"), resolved != realSupport,
              !resolved.hasPrefix(realSupport + "/") else {
            throw TestIsolationError.notRedirected(resolved)
        }
        return base.appendingPathComponent("Copia", isDirectory: true)
    }

    /// Checks isolation, then deletes the isolated `Copia` support folder so each
    /// test starts with no blobs, thumbnails or escrow keys.
    /// - Throws: `TestIsolationError` if not isolated, or a file error.
    static func resetIsolatedSupportDirectory() throws {
        let dir = try isolatedSupportDirectory()
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
    }

    /// Creates an in-memory database migrated to the latest schema.
    /// - Returns: A migrated in-memory `DatabaseQueue`.
    /// - Throws: A database error if migration fails.
    static func makeMigratedQueue() throws -> DatabaseQueue {
        let queue = try DatabaseQueue()
        try AppDatabase.migrator.migrate(queue)
        return queue
    }

    /// Builds a clip item with sensible defaults for tests.
    /// - Parameters:
    ///   - id: The item identifier.
    ///   - kind: The content kind.
    ///   - text: The text content; also used as the preview and, if `hash` is nil, the hash source.
    ///   - hash: The content hash; defaults to one derived from `text`.
    ///   - blobPath: The relative blob path, if any.
    ///   - appId: The source app bundle identifier.
    ///   - appName: The source app display name.
    ///   - isPinned: Whether the item is pinned.
    ///   - boardId: The board the item is on, if any.
    ///   - title: The card title, if any.
    ///   - createdAt: Capture time.
    ///   - lastUsedAt: Last use time; defaults to `createdAt`.
    /// - Returns: The new item (not stored).
    static func makeItem(id: String = UUID().uuidString,
                         kind: ClipKind = .text,
                         text: String? = "hello",
                         hash: String? = nil,
                         blobPath: String? = nil,
                         appId: String? = "com.example.editor",
                         appName: String? = "Editor",
                         isPinned: Bool = false,
                         boardId: String? = nil,
                         title: String? = nil,
                         createdAt: Date = Date(),
                         lastUsedAt: Date? = nil) -> ClipItem {
        ClipItem(id: id, kind: kind, textContent: text, blobPath: blobPath, previewText: text,
                 sourceAppId: appId, sourceAppName: appName,
                 contentHash: hash ?? "hash:" + (text ?? id),
                 isPinned: isPinned, createdAt: createdAt, lastUsedAt: lastUsedAt ?? createdAt,
                 boardId: boardId, title: title)
    }

    /// Draws a solid-color image with partial transparency.
    /// - Parameters:
    ///   - width: Width in pixels.
    ///   - height: Height in pixels.
    /// - Returns: The image.
    static func makeImage(width: Int, height: Int) -> CGImage {
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.8, alpha: 0.5))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()!
    }

    /// Encodes a test image as PNG.
    /// - Parameters:
    ///   - width: Width in pixels.
    ///   - height: Height in pixels.
    /// - Returns: The PNG bytes.
    static func makePNG(width: Int, height: Int) -> Data {
        let output = NSMutableData()
        let destination = CGImageDestinationCreateWithData(output as CFMutableData,
                                                           UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(destination, makeImage(width: width, height: height), nil)
        CGImageDestinationFinalize(destination)
        return output as Data
    }

    /// Reads the pixel size and type of an image file.
    /// - Parameter url: The image file.
    /// - Returns: Width, height and uniform type identifier, or `nil` if unreadable.
    static func imageInfo(at url: URL) -> (width: Int, height: Int, type: String)? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let type = CGImageSourceGetType(source) as String?,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return (width, height, type)
    }
}

/// Base class for tests that touch files: verifies isolation from the real
/// Application Support folder and clears the isolated support folder before and
/// after each test.
class IsolatedTestCase: XCTestCase {
    /// Checks isolation and starts the test with an empty isolated support folder.
    /// - Throws: `TestIsolationError` if the process is not isolated, which fails
    ///   the test before anything is written.
    override func setUpWithError() throws {
        try super.setUpWithError()
        try TestSupport.resetIsolatedSupportDirectory()
    }

    /// Removes everything the test wrote to the isolated support folder.
    /// - Throws: A file error if cleanup fails.
    override func tearDownWithError() throws {
        try TestSupport.resetIsolatedSupportDirectory()
        try super.tearDownWithError()
    }
}
