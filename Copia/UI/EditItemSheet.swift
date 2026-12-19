import AppKit
import SwiftUI

/// Paste.app-style editor for text items:
/// Cancel / B I U S / Save on top, a character-word-line counter at the bottom.
struct EditItemSheet: View {
    /// The panel view model providing the item being edited and save/cancel actions.
    @Bindable var model: PanelViewModel
    /// Backing state exposing formatting commands to the embedded text view.
    @State private var editor = RichEditorState()

    /// Builds the editor: a formatting toolbar, the rich text field, and a stats bar.
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            RichTextEditor(state: editor,
                           initialItem: model.editingItem,
                           initialRichData: model.editingRichData,
                           onTextChange: { model.editingText = $0 })
                .background(Color(nsColor: .textBackgroundColor).opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.horizontal, 12)
            statsBar
        }
        .frame(minWidth: 480, minHeight: 320)
        // A decrypted locked item must not stay on screen once sharing starts.
        .onChange(of: model.isPrivacyMode) { _, sharing in
            if sharing, model.editingItem?.isLocked == true {
                model.closeLockedEditor(reason: "The editor was closed because your screen is being shared. Unsaved changes were not kept.")
            }
        }
    }

    // MARK: Top bar

    /// The top bar with Cancel, bold/italic/underline/strikethrough buttons, and Save.
    private var toolbar: some View {
        HStack {
            Button("Cancel") { model.cancelEdit() }
                .keyboardShortcut(.cancelAction)

            Spacer()

            HStack(spacing: 18) {
                formatButton("bold", shortcut: "b") { editor.toggleTrait(.boldFontMask) }
                formatButton("italic", shortcut: "i") { editor.toggleTrait(.italicFontMask) }
                formatButton("underline", shortcut: "u") { editor.toggleUnderline() }
                formatButton("strikethrough") { editor.toggleStrikethrough() }
            }

            Spacer()

            Button("Save") {
                model.saveEdit(rtfData: editor.rtfDataIfFormatted())
            }
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    /// Builds a plain icon button for a formatting action, optionally bound to a Command-key shortcut.
    /// - Parameters:
    ///   - symbol: The SF Symbol name for the button's icon.
    ///   - shortcut: Optional key equivalent triggered with the Command modifier.
    ///   - action: The formatting action to perform when tapped.
    /// - Returns: The configured button view.
    private func formatButton(_ symbol: String, shortcut: KeyEquivalent? = nil,
                              action: @escaping () -> Void) -> some View {
        let button = Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        return Group {
            if let shortcut {
                button.keyboardShortcut(shortcut, modifiers: .command)
            } else {
                button
            }
        }
    }

    // MARK: Bottom counter

    /// The bottom bar showing live character, word, and line counts for the edited text.
    private var statsBar: some View {
        let text = model.editingText
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        let lines = text.isEmpty ? 0 : text.components(separatedBy: .newlines).count
        return HStack(spacing: 6) {
            Text("\(text.count) characters")
            Text("·").foregroundStyle(.tertiary)
            Text("\(words) \(words == 1 ? "word" : "words")")
            Text("·").foregroundStyle(.tertiary)
            Text("\(lines) \(lines == 1 ? "line" : "lines")")
            Spacer()
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Editor window

/// Presents the editor in a standalone window centered on screen,
/// resizable from its edges.
@MainActor
final class EditorWindowController {
    /// The shared singleton controller for the editor window.
    static let shared = EditorWindowController()
    /// The currently presented editor window, or nil when dismissed.
    private var window: NSWindow?

    /// Presents the editor window centered on screen, hosting `EditItemSheet` for the given model.
    /// - Parameter model: The panel view model driving the editor's content.
    func present(model: PanelViewModel) {
        dismiss()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 400),
            styleMask: [.titled, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        [.closeButton, .miniaturizeButton, .zoomButton].forEach {
            window.standardWindowButton($0)?.isHidden = true
        }
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.minSize = NSSize(width: 480, height: 320)
        window.isMovableByWindowBackground = true
        // Like the panel, keep the editor out of screen sharing and recordings: it
        // can show a decrypted locked item.
        window.sharingType = .none
        window.contentView = NSHostingView(rootView: EditItemSheet(model: model))
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    /// Closes and releases the editor window if one is presented.
    func dismiss() {
        window?.orderOut(nil)
        window = nil
    }
}

// MARK: - Rich text editor (NSTextView)

/// Holds a reference to the text view so formatting commands can reach it.
@MainActor
final class RichEditorState {
    /// Weak reference to the managed text view, set by `RichTextEditor`.
    weak var textView: NSTextView?

    /// Toggles a bold/italic font trait across the current selection.
    /// - Parameter trait: The font trait mask to add or remove.
    func toggleTrait(_ trait: NSFontTraitMask) {
        guard let tv = textView, let storage = tv.textStorage else { return }
        let range = tv.selectedRange()
        guard range.length > 0 else { return }
        let fm = NSFontManager.shared
        storage.beginEditing()
        storage.enumerateAttribute(.font, in: range) { value, subRange, _ in
            let font = value as? NSFont ?? .systemFont(ofSize: NSFont.systemFontSize)
            let has = fm.traits(of: font).contains(trait)
            let newFont = has
                ? fm.convert(font, toNotHaveTrait: trait)
                : fm.convert(font, toHaveTrait: trait)
            storage.addAttribute(.font, value: newFont, range: subRange)
        }
        storage.endEditing()
    }

    /// Toggles underline styling across the current selection.
    func toggleUnderline() { toggleStyleAttribute(.underlineStyle) }
    /// Toggles strikethrough styling across the current selection.
    func toggleStrikethrough() { toggleStyleAttribute(.strikethroughStyle) }

    /// Toggles a single-line style attribute (underline/strikethrough) over the selection.
    /// - Parameter key: The attributed-string key to toggle.
    private func toggleStyleAttribute(_ key: NSAttributedString.Key) {
        guard let tv = textView, let storage = tv.textStorage else { return }
        let range = tv.selectedRange()
        guard range.length > 0 else { return }
        let current = storage.attribute(key, at: range.location, effectiveRange: nil) as? Int
        let newValue = (current ?? 0) == 0 ? NSUnderlineStyle.single.rawValue : 0
        storage.addAttribute(key, value: newValue, range: range)
    }

    /// Returns RTF data if the content carries any formatting; nil if it is plain text.
    /// - Returns: RTF-encoded data when bold/italic/underline/strikethrough is present, otherwise nil.
    func rtfDataIfFormatted() -> Data? {
        guard let tv = textView, let storage = tv.textStorage, storage.length > 0 else { return nil }
        var formatted = false
        let full = NSRange(location: 0, length: storage.length)
        let fm = NSFontManager.shared
        storage.enumerateAttributes(in: full) { attrs, _, stop in
            if let font = attrs[.font] as? NSFont,
               !fm.traits(of: font).intersection([.boldFontMask, .italicFontMask]).isEmpty {
                formatted = true
            }
            if (attrs[.underlineStyle] as? Int ?? 0) != 0 { formatted = true }
            if (attrs[.strikethroughStyle] as? Int ?? 0) != 0 { formatted = true }
            if formatted { stop.pointee = true }
        }
        guard formatted else { return nil }
        return storage.rtf(from: full, documentAttributes: [:])
    }
}

/// A rich text field wrapping NSTextView for SwiftUI.
struct RichTextEditor: NSViewRepresentable {
    /// Shared state that exposes formatting commands and holds the text view reference.
    let state: RichEditorState
    /// The item whose content seeds the editor, or nil for an empty editor.
    let initialItem: ClipItem?
    /// The formatted (RTF/HTML) content to show, when the caller already has it in
    /// memory (a revealed locked item, whose blob on disk is encrypted). When `nil`,
    /// a rich item's formatting is read from its blob file.
    var initialRichData: Data? = nil
    /// Called with the plain-text string whenever the content changes.
    let onTextChange: (String) -> Void

    /// Creates and configures the scrollable text view, loading initial rich or plain content.
    /// - Parameter context: The representable context providing the coordinator.
    /// - Returns: The scroll view wrapping the configured text view.
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        let textView = ConcealingTextView(frame: NSRect(origin: .zero, size: scroll.contentSize))
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude,
                                  height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        scroll.documentView = textView
        let isLocked = initialItem?.isLocked == true
        // Copies and drags out of a locked item's editor are marked concealed, so
        // Copia (and other clipboard managers) do not store the decrypted text.
        textView.concealsCopies = isLocked
        if isLocked, #available(macOS 15.0, *) {
            // Keep decrypted text away from Writing Tools.
            textView.writingToolsBehavior = .none
        }
        textView.isRichText = true
        textView.allowsUndo = true
        textView.font = .systemFont(ofSize: 13)
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.drawsBackground = false
        scroll.drawsBackground = false
        textView.delegate = context.coordinator

        // Initial content: load the RTF/HTML payload for rich items, otherwise plain text.
        if let item = initialItem {
            if item.kind == .rich,
               // A locked item's blob on disk is encrypted; only use what was revealed.
               let data = initialRichData ?? (item.isLocked ? nil : item.blobPath
                   .flatMap(BlobStore.absoluteURL(for:))
                   .flatMap({ try? Data(contentsOf: $0) })),
               let attributed = NSAttributedString(
                   rtf: data, documentAttributes: nil)
                   ?? NSAttributedString(html: data, documentAttributes: nil) {
                textView.textStorage?.setAttributedString(attributed)
            } else {
                textView.string = item.textContent ?? ""
            }
        }
        textView.textColor = .textColor

        state.textView = textView
        onTextChange(textView.string)
        return scroll
    }

    /// No-op update; the text view manages its own state after creation.
    /// - Parameters:
    ///   - nsView: The scroll view to update.
    ///   - context: The representable context.
    func updateNSView(_ nsView: NSScrollView, context: Context) {}

    /// Creates the coordinator that forwards text-change notifications.
    /// - Returns: A configured `Coordinator`.
    func makeCoordinator() -> Coordinator {
        Coordinator(onTextChange: onTextChange)
    }

    /// Acts as the text view's delegate, relaying edits to the SwiftUI layer.
    final class Coordinator: NSObject, NSTextViewDelegate {
        /// Callback invoked with the latest text on each change.
        let onTextChange: (String) -> Void
        /// Creates a coordinator with the given text-change callback.
        /// - Parameter onTextChange: Closure called with the updated text.
        init(onTextChange: @escaping (String) -> Void) {
            self.onTextChange = onTextChange
        }

        /// Handles text-change notifications and forwards the current string.
        /// - Parameter notification: The change notification whose object is the text view.
        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            onTextChange(tv.string)
        }
    }
}

/// The editor's text view. While it shows a decrypted locked item, everything it
/// writes to a pasteboard (copy, cut, drag) is marked concealed, so clipboard
/// managers, Copia included, do not save the text.
final class ConcealingTextView: NSTextView {
    /// Whether pasteboard writes are marked concealed.
    var concealsCopies = false

    /// The nspasteboard.org marker for content that clipboard managers must not store.
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")

    /// Writes the selection like a normal text view, then marks it concealed when
    /// `concealsCopies` is on.
    /// - Parameters:
    ///   - pboard: The pasteboard to write to.
    ///   - types: The types to write.
    /// - Returns: `true` if the selection was written.
    override func writeSelection(to pboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        let written = super.writeSelection(to: pboard, types: types)
        if written, concealsCopies {
            pboard.addTypes([Self.concealedType], owner: nil)
            pboard.setData(Data(), forType: Self.concealedType)
        }
        return written
    }
}
