import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Saves small JPEG versions of image blobs next to them on disk, so cards do not
/// have to decode and downscale the full image again on every launch.
///
/// A thumbnail lives in the same folder as its blob: `blobs/X.png` gets
/// `blobs/X.thumb.jpg`. Only plaintext image blobs (`.png`) get one; sealed blobs
/// of locked items never do, because a thumbnail would leak their content.
nonisolated enum ThumbnailStore {
    /// Longest side of a thumbnail in pixels: a card is 240 points wide and about
    /// as tall, so this stays sharp on Retina screens.
    static let maxPixelSize = 640

    /// JPEG compression quality used for thumbnails (0 = smallest, 1 = best).
    private static let jpegQuality = 0.8

    /// Builds the relative path of a blob's thumbnail: `blobs/X.png` becomes
    /// `blobs/X.thumb.jpg`, in the same folder as the blob.
    /// - Parameter blobPath: The blob's relative path as stored in the database.
    /// - Returns: The thumbnail's relative path.
    static func thumbnailPath(forBlobPath blobPath: String) -> String {
        let base = (blobPath as NSString).deletingPathExtension
        return base + ".thumb.jpg"
    }

    /// Makes a downscaled JPEG from image bytes and writes it atomically next to
    /// the blob, readable only by the user (0600).
    /// - Parameters:
    ///   - data: The full image bytes.
    ///   - blobPath: The relative path of the image blob the thumbnail belongs to.
    /// - Returns: `true` if the thumbnail was written; `false` if the blob is not a
    ///   plaintext image blob, the bytes are not an image, or writing failed.
    @discardableResult
    static func write(fromImageData data: Data, forBlobPath blobPath: String) -> Bool {
        guard isThumbnailable(blobPath),
              let source = CGImageSourceCreateWithData(data as CFData, nil)
        else { return false }
        return write(from: source, forBlobPath: blobPath)
    }

    /// Makes a downscaled JPEG from an image file and writes it atomically next to
    /// the blob, readable only by the user (0600). Used to create thumbnails lazily
    /// for items captured before thumbnails were saved.
    /// - Parameters:
    ///   - url: The full image file.
    ///   - blobPath: The relative path of the image blob the thumbnail belongs to.
    /// - Returns: `true` if the thumbnail was written; `false` if the blob is not a
    ///   plaintext image blob, the file is not an image, or writing failed.
    @discardableResult
    static func write(fromImageAt url: URL, forBlobPath blobPath: String) -> Bool {
        guard isThumbnailable(blobPath),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        else { return false }
        return write(from: source, forBlobPath: blobPath)
    }

    /// Deletes the thumbnail file of a blob if it exists. Errors are ignored.
    /// - Parameter blobPath: The relative path of the blob whose thumbnail to delete.
    static func remove(forBlobPath blobPath: String) {
        guard let url = BlobStore.absoluteURL(for: thumbnailPath(forBlobPath: blobPath)) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Deletes thumbnail files left behind by a crash or an interrupted write:
    /// half-written temporary files, and thumbnails whose image blob no longer
    /// exists (for example a crash between locking an image and removing its
    /// thumbnail). Touches the disk; call it off the main thread.
    static func sweepLeftovers() {
        guard let blobs = BlobStore.absoluteURL(for: "blobs") else { return }
        let fileManager = FileManager.default
        guard let names = try? fileManager.contentsOfDirectory(atPath: blobs.path) else { return }
        let present = Set(names)
        for name in names {
            let isTemporary = name.hasPrefix(".") && name.hasSuffix(".thumb.tmp")
            let isOrphan = name.hasSuffix(".thumb.jpg")
                && !present.contains(String(name.dropLast(".thumb.jpg".count)) + ".png")
            if isTemporary || isOrphan {
                try? fileManager.removeItem(at: blobs.appendingPathComponent(name))
            }
        }
    }

    /// Tells whether a blob may have a thumbnail: only plaintext PNG image blobs.
    /// - Parameter blobPath: The blob's relative path.
    /// - Returns: `true` for `.png` blobs, `false` for everything else (including `.sealed`).
    private static func isThumbnailable(_ blobPath: String) -> Bool {
        (blobPath as NSString).pathExtension.lowercased() == "png"
    }

    /// Downscales the first image of a source, encodes it as JPEG and writes it
    /// atomically to the blob's thumbnail path.
    /// - Parameters:
    ///   - source: The image source holding the full image.
    ///   - blobPath: The relative path of the image blob the thumbnail belongs to.
    /// - Returns: `true` if the thumbnail was written, otherwise `false`.
    private static func write(from source: CGImageSource, forBlobPath blobPath: String) -> Bool {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let jpeg = jpegData(of: flattened(image)),
              let url = BlobStore.absoluteURL(for: thumbnailPath(forBlobPath: blobPath))
        else { return false }
        return writeAtomically(jpeg, to: url)
    }

    /// Draws an image with transparency onto white, because JPEG has no alpha
    /// channel and would otherwise turn transparent areas black.
    /// - Parameter image: The image to flatten.
    /// - Returns: An opaque copy, or the image itself if it has no alpha or drawing fails.
    private static func flattened(_ image: CGImage) -> CGImage {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return image
        default: break
        }
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return image }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage() ?? image
    }

    /// Encodes an image as JPEG.
    /// - Parameter image: The image to encode.
    /// - Returns: The JPEG bytes, or `nil` if encoding failed.
    private static func jpegData(of image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: jpegQuality]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    /// Writes bytes to a uniquely named temporary file (created with 0600) in the
    /// destination folder and renames it over the destination, so readers never
    /// see a half-written thumbnail.
    /// - Parameters:
    ///   - data: The bytes to write.
    ///   - url: The final file location.
    /// - Returns: `true` if the file is in place, otherwise `false`.
    private static func writeAtomically(_ data: Data, to url: URL) -> Bool {
        let fileManager = FileManager.default
        let directory = url.deletingLastPathComponent()
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let temporary = directory.appendingPathComponent(".\(UUID().uuidString).thumb.tmp")
        guard fileManager.createFile(
            atPath: temporary.path, contents: data,
            attributes: [.posixPermissions: NSNumber(value: Int16(0o600))])
        else { return false }
        guard rename(temporary.path, url.path) == 0 else {
            try? fileManager.removeItem(at: temporary)
            return false
        }
        return true
    }
}
