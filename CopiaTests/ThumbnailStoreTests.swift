import Foundation
import UniformTypeIdentifiers
import XCTest
@testable import Copia

/// Tests for `ThumbnailStore`: path mapping, which blobs get thumbnails, size,
/// permissions, removal and the leftover sweep. Files live in the isolated
/// support folder only.
final class ThumbnailStoreTests: IsolatedTestCase {
    /// The isolated blobs folder, created for each test.
    private var blobs: URL!

    /// Creates the isolated blobs folder.
    /// - Throws: A file error, or an isolation error from the base class.
    override func setUpWithError() throws {
        try super.setUpWithError()
        blobs = try AppDatabase.supportDirectory().appendingPathComponent("blobs", isDirectory: true)
        try FileManager.default.createDirectory(at: blobs, withIntermediateDirectories: true)
    }

    /// Returns the absolute URL of a blob-relative path.
    /// - Parameter relativePath: A path like `blobs/X.png`.
    /// - Returns: The absolute URL.
    /// - Throws: An `XCTUnwrap` failure if `BlobStore.absoluteURL(for:)` returns `nil`.
    private func url(_ relativePath: String) throws -> URL {
        try XCTUnwrap(BlobStore.absoluteURL(for: relativePath))
    }

    /// Writes an empty placeholder file into the blobs folder.
    /// - Parameter name: The file name.
    private func touch(_ name: String) {
        FileManager.default.createFile(atPath: blobs.appendingPathComponent(name).path, contents: Data([0]))
    }

    /// The thumbnail sits next to its blob with the extension replaced.
    func testThumbnailPathMapping() {
        XCTAssertEqual(ThumbnailStore.thumbnailPath(forBlobPath: "blobs/ABC.png"), "blobs/ABC.thumb.jpg")
        XCTAssertEqual(ThumbnailStore.thumbnailPath(forBlobPath: "blobs/ABC.sealed"), "blobs/ABC.thumb.jpg")
        XCTAssertEqual(ThumbnailStore.thumbnailPath(forBlobPath: "blobs/a.b.png"), "blobs/a.b.thumb.jpg")
    }

    /// A large PNG gets a JPEG thumbnail whose longest side is 640 pixels, with
    /// the aspect ratio kept and owner-only (0600) permissions, inside the
    /// isolated folder.
    /// - Throws: A file error.
    func testWritesDownscaledJPEGWithOwnerOnlyPermissions() throws {
        let png = TestSupport.makePNG(width: 2000, height: 1000)
        XCTAssertTrue(ThumbnailStore.write(fromImageData: png, forBlobPath: "blobs/big.png"))

        let thumb = try url("blobs/big.thumb.jpg")
        XCTAssertTrue(thumb.path.hasPrefix(try TestSupport.isolatedSupportDirectory().path))
        let info = try XCTUnwrap(TestSupport.imageInfo(at: thumb))
        XCTAssertEqual(info.type, UTType.jpeg.identifier)
        XCTAssertEqual(max(info.width, info.height), ThumbnailStore.maxPixelSize)
        XCTAssertEqual(ThumbnailStore.maxPixelSize, 640)
        XCTAssertEqual(info.width, 640)
        XCTAssertEqual(info.height, 320)
        let attributes = try FileManager.default.attributesOfItem(atPath: thumb.path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)

        // No temporary file is left behind.
        let names = try FileManager.default.contentsOfDirectory(atPath: blobs.path)
        XCTAssertEqual(names, ["big.thumb.jpg"])
    }

    /// A small image is not enlarged, and a thumbnail can be made from a file.
    /// - Throws: A file error.
    func testSmallImageFromFileIsNotUpscaled() throws {
        let png = TestSupport.makePNG(width: 50, height: 80)
        let blob = try url("blobs/small.png")
        try png.write(to: blob)
        XCTAssertTrue(ThumbnailStore.write(fromImageAt: blob, forBlobPath: "blobs/small.png"))
        let info = try XCTUnwrap(TestSupport.imageInfo(at: try url("blobs/small.thumb.jpg")))
        XCTAssertEqual(info.width, 50)
        XCTAssertEqual(info.height, 80)
    }

    /// Only plaintext `.png` blobs get thumbnails: never sealed (locked) or RTF
    /// blobs, and bytes that are not an image are refused.
    /// - Throws: A file error.
    func testOnlyPNGBlobsGetThumbnails() throws {
        let png = TestSupport.makePNG(width: 10, height: 10)
        XCTAssertFalse(ThumbnailStore.write(fromImageData: png, forBlobPath: "blobs/locked.sealed"))
        XCTAssertFalse(ThumbnailStore.write(fromImageData: png, forBlobPath: "blobs/doc.rtf"))
        XCTAssertFalse(ThumbnailStore.write(fromImageData: Data("not an image".utf8), forBlobPath: "blobs/bad.png"))
        XCTAssertTrue(ThumbnailStore.write(fromImageData: png, forBlobPath: "blobs/UPPER.PNG"))
        let names = try FileManager.default.contentsOfDirectory(atPath: blobs.path)
        XCTAssertEqual(names, ["UPPER.thumb.jpg"])
    }

    /// Removing deletes the thumbnail and ignores a missing one.
    /// - Throws: A file error.
    func testRemoveDeletesThumbnail() throws {
        let png = TestSupport.makePNG(width: 10, height: 10)
        XCTAssertTrue(ThumbnailStore.write(fromImageData: png, forBlobPath: "blobs/r.png"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: try url("blobs/r.thumb.jpg").path))
        ThumbnailStore.remove(forBlobPath: "blobs/r.png")
        XCTAssertFalse(FileManager.default.fileExists(atPath: try url("blobs/r.thumb.jpg").path))
        ThumbnailStore.remove(forBlobPath: "blobs/never-existed.png")
    }

    /// The sweep deletes half-written temporary files and thumbnails whose PNG is
    /// gone, and keeps everything else.
    /// - Throws: A file error.
    func testSweepLeftoversRemovesTemporaryAndOrphanFiles() throws {
        let kept = ["A.png", "A.thumb.jpg", "C.rtf", "D.sealed", "x.thumb.tmp", ".hidden"]
        let removed = [".1234-ABCD.thumb.tmp", "B.thumb.jpg", "D.thumb.jpg"]
        for name in kept + removed { touch(name) }

        ThumbnailStore.sweepLeftovers()

        let remaining = Set(try FileManager.default.contentsOfDirectory(atPath: blobs.path))
        XCTAssertEqual(remaining, Set(kept))
    }

    /// The sweep does nothing (and does not fail) when the blobs folder is missing.
    /// - Throws: A file error.
    func testSweepWithoutBlobsFolderIsHarmless() throws {
        try FileManager.default.removeItem(at: blobs)
        ThumbnailStore.sweepLeftovers()
        XCTAssertFalse(FileManager.default.fileExists(atPath: blobs.path))
    }
}
