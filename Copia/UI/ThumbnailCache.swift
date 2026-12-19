import AppKit
import ImageIO

/// A downscaled card image and the size of the full image it was made from.
nonisolated struct Thumbnail: @unchecked Sendable {
    /// The downscaled image, small enough to draw a card quickly.
    let image: CGImage
    /// Width of the original image in pixels.
    let pixelWidth: Int
    /// Height of the original image in pixels.
    let pixelHeight: Int
}

/// Makes and caches small versions of image items for the cards.
///
/// Cards used to decode the full image file on every redraw; a multi-megapixel
/// screenshot made scrolling and selection changes stutter. Thumbnails are made
/// once with ImageIO, off the main thread, saved next to the blob by
/// `ThumbnailStore` so later launches only decode the small JPEG, and kept in a
/// memory cache bounded by decoded size.
nonisolated enum ThumbnailCache {
    /// Upper bound, in bytes of decoded pixels, for the memory cache (about 40 MB).
    private static let memoryCostLimit = 40 * 1024 * 1024

    /// Thumbnails by key; bounded by decoded size and count, and the cache also
    /// evicts entries under memory pressure.
    private static let cache: NSCache<NSString, CacheBox> = {
        let cache = NSCache<NSString, CacheBox>()
        cache.totalCostLimit = memoryCostLimit
        cache.countLimit = 300
        return cache
    }()

    /// Wraps a `Thumbnail` so it can be stored in `NSCache`.
    private final class CacheBox: @unchecked Sendable {
        /// The cached thumbnail.
        let thumbnail: Thumbnail
        /// Creates a box holding the thumbnail.
        /// - Parameter thumbnail: The thumbnail to keep.
        init(_ thumbnail: Thumbnail) { self.thumbnail = thumbnail }
    }

    /// Returns the cached thumbnail for a key without doing any work.
    /// - Parameter key: The cache key, such as an item's blob path.
    /// - Returns: The thumbnail, or `nil` if it is not in memory.
    static func cached(_ key: String) -> Thumbnail? {
        cache.object(forKey: key as NSString)?.thumbnail
    }

    /// Returns the thumbnail of an image blob: from memory, else from the saved
    /// thumbnail file next to the blob, else made from the full image (and saved
    /// for next time). Can be slow; call it off the main thread.
    /// - Parameters:
    ///   - url: The full image file.
    ///   - key: The item's blob path; used as the cache key and to find the
    ///     thumbnail file on disk.
    /// - Returns: The thumbnail, or `nil` if neither the saved thumbnail nor the
    ///   full image can be read.
    static func thumbnail(of url: URL, key: String) -> Thumbnail? {
        // Only plaintext image blobs have thumbnails; never read a `.sealed` file.
        guard key.lowercased().hasSuffix(".png") else { return nil }
        if let cached = cached(key) { return cached }
        let result = loadOrMake(of: url, key: key)
        // The item may have been locked or deleted meanwhile (its plaintext blob is
        // then gone); do not keep a copy of it in memory.
        if result != nil, !FileManager.default.fileExists(atPath: url.path) {
            evict(key)
            return nil
        }
        return result
    }

    /// Drops a thumbnail from the memory cache. Called when its blob is deleted or
    /// replaced by a sealed copy on lock.
    /// - Parameter key: The item's blob path.
    static func evict(_ key: String) {
        cache.removeObject(forKey: key as NSString)
    }

    /// Returns the saved thumbnail of a blob, making and saving it if needed, and
    /// keeps it in the memory cache.
    /// - Parameters:
    ///   - url: The full image file.
    ///   - key: The item's blob path.
    /// - Returns: The thumbnail, or `nil` if neither the saved thumbnail nor the
    ///   full image can be read.
    private static func loadOrMake(of url: URL, key: String) -> Thumbnail? {
        if let fromDisk = loadSaved(original: url, key: key) {
            store(fromDisk, key: key)
            return fromDisk
        }
        // No usable saved thumbnail (missing or corrupt): make it from the full
        // image, save it, and read the saved file back so every launch shows the
        // same picture.
        if ThumbnailStore.write(fromImageAt: url, forBlobPath: key) {
            // The item may have been locked or deleted while the thumbnail was being
            // made; its plaintext blob is then gone and the new thumbnail would be a
            // leftover readable copy of it.
            guard FileManager.default.fileExists(atPath: url.path) else {
                ThumbnailStore.remove(forBlobPath: key)
                return nil
            }
            if let fromDisk = loadSaved(original: url, key: key) {
                store(fromDisk, key: key)
                return fromDisk
            }
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let made = make(from: source)
        else { return nil }
        store(made, key: key)
        return made
    }

    /// Makes a thumbnail of image bytes without caching it in memory or on disk.
    /// Used for revealed locked items, whose decrypted content must not outlive
    /// the card showing it. Slow for large images; call it off the main thread.
    /// - Parameter data: The image bytes.
    /// - Returns: The thumbnail, or `nil` if the bytes are not an image.
    static func uncachedThumbnail(of data: Data) -> Thumbnail? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return make(from: source)
    }

    /// Puts a thumbnail in the memory cache, costed by its decoded pixel bytes.
    /// - Parameters:
    ///   - thumbnail: The thumbnail to keep.
    ///   - key: The cache key.
    private static func store(_ thumbnail: Thumbnail, key: String) {
        let cost = thumbnail.image.bytesPerRow * thumbnail.image.height
        cache.setObject(CacheBox(thumbnail), forKey: key as NSString, cost: cost)
    }

    /// Decodes the saved thumbnail file of a blob and reads the full image's
    /// pixel size from the original file's header (no full decode).
    /// - Parameters:
    ///   - original: The full image file.
    ///   - key: The item's blob path.
    /// - Returns: The thumbnail, or `nil` if there is no saved file or it cannot be decoded.
    private static func loadSaved(original: URL, key: String) -> Thumbnail? {
        guard let thumbURL = BlobStore.absoluteURL(for: ThumbnailStore.thumbnailPath(forBlobPath: key)),
              FileManager.default.fileExists(atPath: thumbURL.path),
              let source = CGImageSourceCreateWithURL(thumbURL as CFURL, nil)
        else { return nil }
        let decodeOptions: [CFString: Any] = [kCGImageSourceShouldCacheImmediately: true]
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, decodeOptions as CFDictionary) else {
            return nil
        }
        var width = image.width
        var height = image.height
        if let originalSource = CGImageSourceCreateWithURL(original as CFURL, nil),
           let size = headerPixelSize(of: originalSource) {
            (width, height) = size
        }
        return Thumbnail(image: image, pixelWidth: width, pixelHeight: height)
    }

    /// Reads an image's pixel size from its header without decoding it.
    /// - Parameter source: The image source.
    /// - Returns: Width and height in pixels, or `nil` if the header has no size.
    private static func headerPixelSize(of source: CGImageSource) -> (Int, Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return (width, height)
    }

    /// Reads the image size from the header and makes a downscaled copy in memory.
    /// - Parameter source: The image source.
    /// - Returns: The thumbnail, or `nil` if the source holds no readable image.
    private static func make(from source: CGImageSource) -> Thumbnail? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: ThumbnailStore.maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let size = headerPixelSize(of: source)
        return Thumbnail(
            image: image,
            pixelWidth: size?.0 ?? image.width,
            pixelHeight: size?.1 ?? image.height)
    }
}
