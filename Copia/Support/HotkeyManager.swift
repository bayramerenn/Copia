import AppKit
import KeyboardShortcuts

/// Declares the app's named keyboard shortcuts for the KeyboardShortcuts library.
extension KeyboardShortcuts.Name {
    /// The global shortcut that toggles the panel open/closed; defaults to Cmd+Shift+V.
    static let togglePanel = Self("togglePanel", default: .init(.v, modifiers: [.command, .shift]))

    /// Selects the next pinboard while the panel is open; defaults to Cmd+Right.
    static let showNextBoard = Self("showNextBoard", default: .init(.rightArrow, modifiers: [.command]))

    /// Selects the previous pinboard while the panel is open; defaults to Cmd+Left.
    static let showPreviousBoard = Self("showPreviousBoard", default: .init(.leftArrow, modifiers: [.command]))

    /// Copies the selected item to the pasteboard (without pasting) while the panel
    /// is open; defaults to Cmd+C. Only active while the panel is visible so it does
    /// not interfere with the system's normal copy behavior.
    static let copySelected = Self("copySelected", default: .init(.c, modifiers: [.command]))
}

/// Binds the global keyboard shortcuts to application actions.
@MainActor
enum HotkeyManager {
    /// Registers the global shortcuts and invokes the matching handler on key-up.
    /// - Parameters:
    ///   - onToggle: Closure called when the toggle-panel shortcut is released.
    ///   - onNextBoard: Closure called when the next-pinboard shortcut is released.
    ///   - onPreviousBoard: Closure called when the previous-pinboard shortcut is released.
    ///   - onCopySelected: Closure called when the copy-selected shortcut is released.
    static func setUp(onToggle: @escaping () -> Void,
                      onNextBoard: @escaping () -> Void,
                      onPreviousBoard: @escaping () -> Void,
                      onCopySelected: @escaping () -> Void) {
        KeyboardShortcuts.onKeyUp(for: .togglePanel) { onToggle() }
        KeyboardShortcuts.onKeyUp(for: .showNextBoard) { onNextBoard() }
        KeyboardShortcuts.onKeyUp(for: .showPreviousBoard) { onPreviousBoard() }
        KeyboardShortcuts.onKeyUp(for: .copySelected) { onCopySelected() }
        // The copy shortcut should only be active while the panel is open; disable
        // it at startup so ⌘C does not break the system's normal copy behavior.
        KeyboardShortcuts.disable(.copySelected)
    }

    /// Turns the copy shortcut off again after Settings changed or reset it.
    ///
    /// The shortcut library registers a shortcut system-wide as soon as it is set,
    /// so recording or resetting "Copy selected item" in Settings (with the panel
    /// closed) made Copia take ⌘C from every app until the panel was next opened
    /// and closed. The panel turns it on again when it opens.
    static func keepCopyShortcutOffWhilePanelClosed() {
        KeyboardShortcuts.disable(.copySelected)
    }
}
