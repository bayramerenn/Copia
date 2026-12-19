import AppKit
import SwiftUI

/// A single clipboard item card in the panel — Paste.app style:
/// a kind-colored header (category + relative time + icon) and a white body.
struct ClipCardView: View {
    /// The clipboard item rendered by this card.
    let item: ClipItem
    /// Whether this card is the currently highlighted selection.
    let isSelected: Bool
    /// The decrypted content when the item is locked and the session is unlocked.
    var revealed: RevealedClip? = nil

    /// The item to render: the decrypted copy for a revealed locked item, otherwise `item`.
    private var shown: ClipItem { revealed?.item ?? item }
    /// When set, the content is hidden by the privacy view (screen sharing or a
    /// remote session) and this line is shown instead; the title, kind and source app
    /// stay visible. `nil` shows the content.
    var maskNote: String? = nil
    /// Whether the privacy view hides the content.
    private var isMasked: Bool { maskNote != nil }
    /// Whether the content must stay hidden (locked and not revealed).
    private var isConcealed: Bool { item.isLocked && revealed == nil }
    /// The card's current height, measured so the drag preview can match the card.
    @State private var cardHeight: CGFloat = 240
    /// The loaded thumbnail of an image item; made off the main thread.
    @State private var loadedThumbnail: Thumbnail?
    /// The pointer's last position over the card, in the card's coordinates; the
    /// drag preview places its thumbnail there.
    @State private var pointerLocation: CGPoint = .zero
    /// Size of the small card shown under the pointer while dragging.
    private static let dragThumbnailSize = CGSize(width: 140, height: 100)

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
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
        .task(id: thumbnailSource) { await loadThumbnail() }
        .background(Color(nsColor: .windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        // Clipping only affects drawing: a wide image filled to the card's height
        // still takes clicks and drags far outside the card, stealing them from
        // the cards beside it. Limit hit testing to the card's own shape.
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.accentColor : Color.black.opacity(0.08),
                        lineWidth: isSelected ? 3 : 1)
        )
        .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
        .onContinuousHover { phase in
            // Lets a mouse press know which card it lands on (see DragSession) and
            // where, so the drag preview can sit under the pointer.
            switch phase {
            case .active(let location):
                DragSession.hoveredItemID = item.id
                pointerLocation = location
            case .ended:
                if DragSession.hoveredItemID == item.id {
                    DragSession.hoveredItemID = nil
                }
            }
        }
        .onDrag {
            dragItemProvider()
        } preview: {
            dragPreview
        }
    }

    /// The image shown under the pointer while the card is dragged.
    ///
    /// SwiftUI centers a drag preview on the dragged view and gives no control over
    /// where it sits relative to the pointer: a small preview drifted away from the
    /// pointer, and a card-sized one covered the board chips the card is dragged
    /// to. The preview is therefore a transparent canvas centered on the card (so
    /// it lines up with it) and padded on every side, holding a small thumbnail
    /// placed just below the pointer wherever the card was grabbed, so the chip
    /// under the pointer stays visible.
    private var dragPreview: some View {
        let size = Self.dragThumbnailSize
        let gap: CGFloat = 12
        // Padding that keeps the thumbnail inside the canvas for any grab point.
        let padX = size.width / 2
        let padY = size.height + gap
        let x = padX + pointerLocation.x - size.width / 2
        let y = padY + pointerLocation.y + gap
        return ZStack(alignment: .topLeading) {
            Color.clear
            VStack(spacing: 0) {
                header
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(width: size.width, height: size.height)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .offset(x: x, y: y)
        }
        .frame(width: 240 + 2 * padX, height: cardHeight + 2 * padY)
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
        // Locked items are never dragged out to other apps; the empty provider
        // still lets them be dropped on a board inside the panel.
        if item.isLocked { return NSItemProvider() }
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
                Text(item.title ?? categoryTitle)
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                Text(item.createdAt.relativeDescription)
                    .font(.system(size: 11))
                    .opacity(0.9)
            }
            Spacer(minLength: 6)
            if item.isLocked {
                // Lock indicator: closed while hidden, open while revealed.
                Image(systemName: isConcealed ? "lock.fill" : "lock.open.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .opacity(0.9)
            }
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

    /// The card body, rendering image, file list, URL, rich text, or plain text per
    /// item kind, or a lock placeholder while a locked item is hidden.
    @ViewBuilder
    private var content: some View {
        if isConcealed {
            lockedPlaceholder
        } else if isMasked {
            maskedPlaceholder
        } else {
            unlockedContent
        }
    }

    /// The placeholder shown instead of the content while the privacy view is on.
    private var maskedPlaceholder: some View {
        VStack(spacing: 6) {
            Image(systemName: "eye.slash.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Hidden")
                .font(.system(size: 13, weight: .semibold))
            Text(maskNote ?? "")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The placeholder shown instead of a locked item's content.
    private var lockedPlaceholder: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("Locked")
                .font(.system(size: 13, weight: .semibold))
            Text("Click to reveal with Touch ID")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// What the thumbnail is made from; changes when a locked item is revealed or hidden.
    private var thumbnailSource: String? {
        guard item.kind == .image, !isConcealed else { return nil }
        if revealed != nil { return "revealed:" + item.id }
        return item.blobPath
    }

    /// The thumbnail to draw: the one loaded for this card, or an already cached one
    /// so a card scrolled back into view does not flash empty.
    private var thumbnail: Thumbnail? {
        if let loadedThumbnail { return loadedThumbnail }
        guard revealed == nil, let path = item.blobPath else { return nil }
        return ThumbnailCache.cached(path)
    }

    /// The thumbnail as an image for SwiftUI, or `nil` while it is loading.
    private var image: NSImage? {
        thumbnail.map { NSImage(cgImage: $0.image, size: .zero) }
    }

    /// Loads the thumbnail of an image item off the main thread. Full images used
    /// to be decoded on every redraw, which made scrolling past large screenshots
    /// stutter. Revealed locked images are not cached beyond this card.
    private func loadThumbnail() async {
        loadedThumbnail = nil
        guard item.kind == .image else { return }
        if let revealed {
            guard let data = revealed.blobData else { return }
            let made = await Task.detached(priority: .userInitiated) {
                ThumbnailCache.uncachedThumbnail(of: data)
            }.value
            // A detached task is not cancelled with this one: if the card was hidden
            // again meanwhile, do not keep the decrypted picture in its state.
            guard !Task.isCancelled else { return }
            loadedThumbnail = made
            return
        }
        guard let path = item.blobPath, let url = BlobStore.absoluteURL(for: path) else { return }
        if let cached = ThumbnailCache.cached(path) {
            loadedThumbnail = cached
            return
        }
        let made = await Task.detached(priority: .userInitiated) {
            ThumbnailCache.thumbnail(of: url, key: path)
        }.value
        guard !Task.isCancelled else { return }
        loadedThumbnail = made
    }

    /// The card body for content that may be shown, rendered per item kind.
    @ViewBuilder
    private var unlockedContent: some View {
        switch item.kind {
        case .image:
            if let image {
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
                Text(shown.textContent ?? "")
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
                    Text(shown.previewText ?? shown.textContent ?? "")
                }
            }
            .font(.system(size: 13))
            .lineLimit(10)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12)
        default:
            Text(shown.previewText ?? shown.textContent ?? "")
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
        let data: Data? = if let revealed {
            revealed.blobData
        } else {
            item.blobPath.flatMap(BlobStore.absoluteURL(for:)).flatMap { try? Data(contentsOf: $0) }
        }
        guard let data,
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

    /// The category name shown in the header when the item has no title; for a
    /// single file, the file name itself.
    private var categoryTitle: String {
        switch item.kind {
        case .text: "Text"
        case .rich: "Rich Text"
        case .image: "Image"
        case .url: "Link"
        case .file:
            // File names of a hidden locked item or of a masked card are not shown.
            if isConcealed || isMasked { "Files" }
            else { fileNames.count == 1 ? (fileNames.first ?? "File") : "\(fileNames.count) Files" }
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
        (shown.textContent ?? "")
            .split(separator: "\n")
            .map { URL(fileURLWithPath: String($0)).lastPathComponent }
    }

    /// The host component of a URL item's content, or nil if not parseable.
    private var urlHost: String? {
        shown.textContent.flatMap(URL.init(string:))?.host
    }

    /// A short detail string per kind: character count, image dimensions, or nil for files.
    private var detailText: String? {
        if isConcealed || isMasked { return nil }
        switch item.kind {
        case .text, .rich, .url:
            let count = shown.textContent?.count ?? 0
            return "\(count) characters"
        case .file:
            return nil
        case .image:
            if let thumbnail {
                return "\(thumbnail.pixelWidth) × \(thumbnail.pixelHeight)"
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
