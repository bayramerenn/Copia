import AppKit
import SwiftUI

/// A single clipboard item card in the panel — Paste.app style:
/// a kind-colored header (category + relative time + icon) and a white body.
struct ClipCardView: View {
    /// The clipboard item rendered by this card.
    let item: ClipItem
    /// Whether this card is the currently highlighted selection.
    let isSelected: Bool

    /// Builds the card with a colored header, type-specific content, optional footer, and drag support.
    var body: some View {
        VStack(spacing: 0) {
            header
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if item.kind != .image {
                footer
            }
        }
        .frame(width: 240)
        .frame(maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.accentColor : Color.black.opacity(0.08),
                        lineWidth: isSelected ? 3 : 1)
        )
        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        .onDrag {
            dragItemProvider()
        } preview: {
            // Fixed-size preview; without one, SwiftUI shrinks the card.
            VStack(spacing: 0) {
                header
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(width: 160, height: 160)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    /// Drag and drop: builds an NSItemProvider based on the content kind; when the
    /// card is dropped on another app, the content is pasted there. For in-panel
    /// drops (assigning to a board), the item id is recorded in DragSession.
    /// - Returns: An item provider for the drag, after recording the item id in `DragSession`.
    private func dragItemProvider() -> NSItemProvider {
        DragSession.draggedItemID = item.id
        return contentItemProvider()
    }

    /// Builds an `NSItemProvider` carrying the item's content appropriate to its kind.
    /// - Returns: A provider exposing the file, URL, or text payload; empty if unavailable.
    private func contentItemProvider() -> NSItemProvider {
        switch item.kind {
        case .image:
            // File-based provider: every target understands a file drop,
            // including Slack, Finder, and editors.
            if let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path),
               let provider = NSItemProvider(contentsOf: url) {
                return provider
            }
            return NSItemProvider()
        case .file:
            let urls = (item.textContent ?? "")
                .split(separator: "\n")
                .map { URL(fileURLWithPath: String($0)) }
            if let first = urls.first, let provider = NSItemProvider(contentsOf: first) {
                return provider
            }
            return NSItemProvider()
        case .url:
            if let text = item.textContent, let url = URL(string: text) {
                return NSItemProvider(object: url as NSURL)
            }
            return NSItemProvider(object: (item.textContent ?? "") as NSString)
        case .text, .rich:
            return NSItemProvider(object: (item.textContent ?? "") as NSString)
        }
    }

    // MARK: Header

    /// The colored top strip showing category, relative time, and source-app or type icon.
    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(categoryTitle)
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                Text(item.createdAt.relativeDescription)
                    .font(.system(size: 11))
                    .opacity(0.9)
            }
            Spacer(minLength: 6)
            if item.isPinned {
                // Pinned-item indicator: a small pin in the header.
                Image(systemName: "pin.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(45))
                    .opacity(0.9)
            }
            if let appIcon = sourceAppIcon {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 32, height: 32)
            } else {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(headerColor.gradient)
    }

    // MARK: Content

    /// The card body, rendering image, file list, URL, rich text, or plain text per item kind.
    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .image:
            if let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path),
               let image = NSImage(contentsOf: url) {
                Color.clear
                    .overlay(
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    )
                    .clipped()
                    .overlay(alignment: .bottomTrailing) {
                        if let detail = detailText {
                            Text(detail)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.black.opacity(0.55), in: Capsule())
                                .padding(8)
                        }
                    }
            } else {
                Label("Image", systemImage: "photo")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        case .file:
            VStack(alignment: .leading, spacing: 4) {
                ForEach(fileNames.prefix(4), id: \.self) { name in
                    HStack(spacing: 5) {
                        Image(systemName: "doc.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(name)
                            .font(.callout)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                if fileNames.count > 4 {
                    Text("+\(fileNames.count - 4) more")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
        case .url:
            VStack(alignment: .leading, spacing: 5) {
                Text(urlHost ?? "")
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text(item.textContent ?? "")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(5)
            }
            .padding(12)
        case .rich:
            Group {
                if let attributed = richPreview {
                    Text(attributed)
                } else {
                    Text(item.previewText ?? item.textContent ?? "")
                }
            }
            .font(.system(size: 13))
            .lineLimit(10)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
        default:
            Text(item.previewText ?? item.textContent ?? "")
                .font(.system(size: 13))
                .lineLimit(10)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(12)
        }
    }

    /// Builds a formatted preview from the item's RTF/HTML payload, stripping embedded
    /// colors and normalizing font size while preserving bold/italic/underline/strikethrough.
    /// - Returns: The sanitized attributed string, or nil if no payload could be loaded.
    private var richPreview: AttributedString? {
        guard let path = item.blobPath,
              let url = BlobStore.absoluteURL(for: path),
              let data = try? Data(contentsOf: url),
              let loaded = NSAttributedString(rtf: data, documentAttributes: nil)
                  ?? NSAttributedString(html: data, documentAttributes: nil)
        else { return nil }

        let mutable = NSMutableAttributedString(attributedString: loaded)
        let full = NSRange(location: 0, length: mutable.length)
        mutable.removeAttribute(.foregroundColor, range: full)
        mutable.removeAttribute(.backgroundColor, range: full)
        // Pin the font size to the card scale; keep the bold/italic traits.
        mutable.enumerateAttribute(.font, in: full) { value, range, _ in
            guard let font = value as? NSFont else { return }
            let traits = NSFontManager.shared.traits(of: font)
            var newFont = NSFont.systemFont(ofSize: 13)
            if traits.contains(.boldFontMask) {
                newFont = NSFontManager.shared.convert(newFont, toHaveTrait: .boldFontMask)
            }
            if traits.contains(.italicFontMask) {
                newFont = NSFontManager.shared.convert(newFont, toHaveTrait: .italicFontMask)
            }
            mutable.addAttribute(.font, value: newFont, range: range)
        }
        return AttributedString(mutable)
    }

    // MARK: Footer

    /// The bottom bar showing the source app name and a size/character detail.
    private var footer: some View {
        HStack(spacing: 4) {
            Text(item.sourceAppName ?? "Unknown")
                .lineLimit(1)
            Spacer(minLength: 8)
            if let detail = detailText {
                Text(detail)
                    .lineLimit(1)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: Category logic

    /// The category name shown in the header; for a single file, the file name itself.
    private var categoryTitle: String {
        switch item.kind {
        case .text: "Text"
        case .rich: "Rich Text"
        case .image: "Image"
        case .url: "Link"
        case .file: fileNames.count == 1 ? (fileNames.first ?? "File") : "\(fileNames.count) Files"
        }
    }

    /// The source app's icon (resolved via bundle id; nil if not found).
    /// - Returns: The source app's icon resolved via its bundle id, or nil if unavailable.
    private var sourceAppIcon: NSImage? {
        guard let bundleId = item.sourceAppId,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId)
        else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    /// The header background color derived from the item's kind.
    private var headerColor: Color { item.kind.tintColor }
    /// The SF Symbol name representing the item's kind.
    private var iconName: String { item.kind.iconName }

    /// For the file kind, textContent holds one file path per line.
    private var fileNames: [String] {
        (item.textContent ?? "")
            .split(separator: "\n")
            .map { URL(fileURLWithPath: String($0)).lastPathComponent }
    }

    /// The host component of a URL item's content, or nil if not parseable.
    private var urlHost: String? {
        item.textContent.flatMap(URL.init(string:))?.host
    }

    /// A short detail string per kind: character count, image dimensions, or nil for files.
    private var detailText: String? {
        switch item.kind {
        case .text, .rich, .url:
            let count = item.textContent?.count ?? 0
            return "\(count) characters"
        case .file:
            return nil
        case .image:
            if let path = item.blobPath,
               let url = BlobStore.absoluteURL(for: path),
               let image = NSImage(contentsOf: url),
               let rep = image.representations.first {
                return "\(rep.pixelsWide) × \(rep.pixelsHigh)"
            }
            return nil
        }
    }
}

/// Adds a human-readable relative-time description to Date.
extension Date {
    /// A relative description like "3 minutes ago"; the first minute reads "Just now".
    var relativeDescription: String {
        let elapsed = Date().timeIntervalSince(self)
        guard elapsed >= 60 else { return "Just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}
