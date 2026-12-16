import AppKit
import CryptoKit
import Defaults
import Foundation

/// Reads `NSPasteboard` contents, determines their kind, skips concealed
/// (password-manager) content, and produces a `ClipItem` ready to store.
nonisolated struct PasteboardReader {
    /// Pasteboard type marking confidential (password) content.
    private static let confidentialType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    /// Store used to persist large payloads (images, rich text) to disk.
    private let blobStore: BlobStore

    /// Creates a reader backed by the given blob store.
    /// - Parameter blobStore: Store where large payloads are written.
    init(blobStore: BlobStore) {
        self.blobStore = blobStore
    }

    /// Reads the current pasteboard content and builds a `ClipItem`.
    /// - Parameters:
    ///   - pasteboard: The pasteboard to read from.
    ///   - sourceApp: The frontmost application at the moment of copying.
    /// - Returns: A populated `ClipItem`, or `nil` if the content is concealed or empty.
    func read(from pasteboard: NSPasteboard,
              sourceApp: NSRunningApplication?) -> ClipItem? {
        guard let types = pasteboard.types, !types.isEmpty else { return nil }

        // Privacy settings: skip ignored apps and concealed or transient content.
        if let bundleId = sourceApp?.bundleIdentifier,
           Defaults[.ignoredAppBundleIds].contains(bundleId) {
            return nil
        }
        if Defaults[.ignoreConfidentialContent], types.contains(Self.confidentialType) {
            return nil
        }

        let now = Date()
        var item = ClipItem(
            id: UUID().uuidString,
            kind: .text,
            textContent: nil,
            blobPath: nil,
            previewText: nil,
            sourceAppId: sourceApp?.bundleIdentifier,
            sourceAppName: sourceApp?.localizedName,
            contentHash: "",
            isPinned: false,
            createdAt: now,
            lastUsedAt: now
        )

        // Priority order: file > rich text > URL > plain text > image.
        // Image comes last: some apps (e.g. JetBrains) also attach an image
        // representation to text copies; the image should not be stored when text is present.
        if types.contains(.fileURL),
           let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
           !urls.isEmpty {
            let paths = urls.map(\.path).joined(separator: "\n")
            item.kind = .file
            item.textContent = paths
            item.previewText = urls.map(\.lastPathComponent).joined(separator: ", ")
            item.contentHash = Self.hash(Data(paths.utf8))
            return item
        }

        if let rtf = pasteboard.data(forType: .rtf) ?? pasteboard.data(forType: .html) {
            let plain = pasteboard.string(forType: .string)
            item.kind = .rich
            item.textContent = plain
            item.blobPath = try? blobStore.save(rtf, fileExtension: types.contains(.rtf) ? "rtf" : "html")
            item.previewText = plain.map(Self.preview)
            item.contentHash = Self.hash(Data((plain ?? "").utf8).isEmpty ? rtf : Data((plain ?? "").utf8))
            return item
        }

        if let string = pasteboard.string(forType: .string), !string.isEmpty {
            item.textContent = string
            item.previewText = Self.preview(string)
            item.contentHash = Self.hash(Data(string.utf8))
            item.kind = Self.looksLikeURL(string) ? .url : .text
            return item
        }

        if let imageData = pasteboard.data(forType: .png) ?? pasteboard.data(forType: .tiff) {
            // Blobs are always PNG (Paster writes them back as .png), so convert TIFF first.
            guard let pngData = Self.pngData(from: imageData),
                  let path = try? blobStore.save(pngData, fileExtension: "png") else { return nil }
            item.kind = .image
            item.blobPath = path
            item.previewText = "Image"
            item.contentHash = Self.hash(imageData)
            return item
        }

        return nil
    }

    /// Builds a short preview string from text, trimming whitespace and capping at 300 characters.
    /// - Parameter text: The full text to summarize.
    /// - Returns: A trimmed preview of at most 300 characters.
    private static func preview(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(300))
    }

    /// Determines whether a string is a single http/https URL with a host.
    /// - Parameter string: The candidate string.
    /// - Returns: `true` if the trimmed string parses as an http(s) URL with a host.
    private static func looksLikeURL(_ string: String) -> Bool {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased()
        else { return false }
        return (scheme == "http" || scheme == "https") && url.host != nil
    }

    /// Computes a lowercase hexadecimal SHA-256 digest used for deduplication.
    /// Returns the image as PNG data, converting it if needed (e.g. from TIFF).
    /// - Parameter data: Image bytes in PNG or any format `NSBitmapImageRep` can read.
    /// - Returns: PNG-encoded data, or `nil` if the image cannot be decoded.
    private static func pngData(from data: Data) -> Data? {
        let pngSignature: [UInt8] = [0x89, 0x50, 0x4E, 0x47]
        if data.prefix(4).elementsEqual(pngSignature) { return data }
        return NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])
    }

    /// - Parameter data: The bytes to hash.
    /// - Returns: The hex-encoded SHA-256 hash.
    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}
