import AppKit
import Defaults
import KeyboardShortcuts
import SwiftUI

/// A floating panel that can receive keyboard input without activating the app.
final class ClipboardPanel: NSPanel {
    /// Keyboard events are forwarded to the view model.
    var viewModel: PanelViewModel?

    /// Allows the panel to become the key window so it can receive keyboard input without activating the app.
    override var canBecomeKey: Bool { true }

    /// Handles ⌘, before the app menu sees it: closes the panel and opens Settings.
    /// Key equivalents never reach `sendEvent(_:)` while a menu item claims them.
    /// - Parameter event: The key-equivalent event.
    /// - Returns: `true` if the event was handled here.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, event.charactersIgnoringModifiers == "," {
            viewModel?.onClose?()
            SettingsWindow.show()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// Captures keys before they travel down the responder chain (to SwiftUI);
    /// otherwise the hosting view swallows some of them.
    /// Intercepts key events before they reach SwiftUI, routing navigation/paste/delete keys to the view model.
    /// Also turns a mouse wheel's vertical scroll into horizontal scroll, since the
    /// panel's card list and board strip only scroll sideways (see `scrollSideways(with:)`).
    /// - Parameter event: The incoming AppKit event.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .scrollWheel, scrollSideways(with: event) {
            return
        }
        if event.type == .keyDown, let viewModel {
            // While a layer such as the editor or a popover is open, keys pass
            // through to that layer untouched (otherwise ⌫ would delete a card).
            if viewModel.editingItem != nil || viewModel.isModalOpen {
                super.sendEvent(event)
                return
            }
            let hasCommand = event.modifierFlags.contains(.command)
            switch event.keyCode {
            case 123: viewModel.moveSelection(by: -1); return   // Left arrow
            case 124: viewModel.moveSelection(by: 1); return    // Right arrow
            case 48:                                            // Tab forward, Shift+Tab backward
                viewModel.moveSelection(by: event.modifierFlags.contains(.shift) ? -1 : 1)
                return
            case 14 where hasCommand:                           // ⌘E: edit the selected item
                viewModel.beginEditSelected()
                return
            case 35 where hasCommand:                           // ⌘P: pin/unpin the selected item
                viewModel.togglePinSelected()
                return
            case 15 where hasCommand:                           // ⌘R: rename the selected item
                viewModel.beginRenameSelected()
                return
            case 37 where hasCommand:                           // ⌘L: lock/unlock the selected item
                viewModel.toggleLockSelected()
                return
            case 36, 76: viewModel.pasteSelected(); return      // Return / Enter
            case 53:                                            // Esc: clear search/filters; close if already empty
                if viewModel.searchText.isEmpty && viewModel.filters.isEmpty {
                    viewModel.onClose?()
                } else {
                    viewModel.searchText = ""
                    viewModel.filters = []
                }
                return
            case 51, 117:
                // Only ⌘⌫ deletes the selected item. A plain ⌫ edits the search text or,
                // when that is empty, removes the last filter token; it never deletes a
                // card, so a stray key press cannot lose data.
                if hasCommand {
                    viewModel.deleteSelected()
                    return
                }
                if viewModel.searchText.isEmpty {
                    if !viewModel.filters.isEmpty {
                        viewModel.removeLastFilter()
                    }
                    return
                }
            default:
                break   // Other keys (typing) flow to the search field.
            }
        }
        super.sendEvent(event)
    }

    /// Points scrolled per line for a line-based (classic) mouse wheel step.
    private static let pointsPerWheelLine: CGFloat = 60

    /// Scrolls the sideways-only scroll area under the pointer by a mouse wheel's
    /// vertical movement.
    ///
    /// Only mouse wheels are handled. Trackpad and Magic Mouse scrolls are gestures
    /// that always carry a phase (or a momentum phase) and already scroll sideways,
    /// so they pass through. Precise deltas cannot tell them apart: smooth-scrolling
    /// mouse drivers (Logitech Options+) also send precise deltas, but no phase.
    /// The scroll area is moved directly: a re-axised copy of the event was ignored
    /// for such precise wheel events. Wheel down scrolls toward later (older) cards.
    /// - Parameter event: A scroll wheel event.
    /// - Returns: `true` if the event was used to scroll sideways and must not be
    ///   passed on; `false` to handle it normally.
    private func scrollSideways(with event: NSEvent) -> Bool {
        guard event.phase.isEmpty, event.momentumPhase.isEmpty,
              abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX),
              let contentView,
              let hit = contentView.hitTest(contentView.convert(event.locationInWindow, from: nil)),
              let scrollView = Self.horizontalScrollView(containing: hit) else { return false }
        let delta = event.hasPreciseScrollingDeltas
            ? event.scrollingDeltaY
            : event.scrollingDeltaY * Self.pointsPerWheelLine
        let clipView = scrollView.contentView
        let maxX = max((scrollView.documentView?.frame.width ?? 0) - clipView.bounds.width, 0)
        var origin = clipView.bounds.origin
        origin.x = min(max(origin.x - delta, 0), maxX)
        clipView.scroll(to: origin)
        scrollView.reflectScrolledClipView(clipView)
        return true
    }

    /// Finds the nearest enclosing scroll view that can scroll sideways but not up and down.
    /// - Parameter view: The view under the pointer.
    /// - Returns: The scroll view, or `nil` if the view is not inside one.
    private static func horizontalScrollView(containing view: NSView) -> NSScrollView? {
        var current: NSView? = view
        while let candidate = current {
            if let scrollView = candidate as? NSScrollView,
               let document = scrollView.documentView {
                let clip = scrollView.contentView.bounds
                if document.frame.width > clip.width + 1, document.frame.height <= clip.height + 1 {
                    return scrollView
                }
            }
            current = candidate.superview
        }
        return nil
    }

    /// Handles the Escape/cancel action, closing the panel unless an editor is open.
    /// - Parameter sender: The object that initiated the cancel operation.
    override func cancelOperation(_ sender: Any?) {
        guard viewModel?.editingItem == nil else { return }
        viewModel?.onClose?()
    }
}

/// Creates the panel, shows/hides it, and wires up the paste flow.
@MainActor
final class PanelController {
    /// The floating panel window that hosts the SwiftUI clipboard UI.
    private let panel: ClipboardPanel
    /// The view model driving the panel's content and interactions.
    private let viewModel: PanelViewModel
    /// Service that pastes a selected item into the previously focused app.
    private let paster: Paster
    /// The clipboard monitor, polled just before showing to capture fresh copies.
    private let monitor: ClipboardMonitor

    /// The frontmost app just before the panel opened; focus is handed back to it.
    private var previousApp: NSRunningApplication?

    /// Event monitor that closes the panel when the user clicks outside it (in another app).
    private var outsideClickMonitor: Any?

    /// Creates the panel, configures its window chrome, and wires up paste/close callbacks.
    /// - Parameters:
    ///   - repository: Data source used to build the panel's view model.
    ///   - vault: The vault used to lock and reveal items.
    ///   - paster: Service used to paste a chosen item into the target app.
    ///   - monitor: Clipboard monitor polled before showing the panel.
    init(repository: ClipRepository, vault: SecureVault, paster: Paster, monitor: ClipboardMonitor) {
        self.paster = paster
        self.monitor = monitor
        self.viewModel = PanelViewModel(repository: repository, vault: vault)
        DragSession.startTracking()

        panel = ClipboardPanel(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 260),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        // Asks macOS to leave the panel out of screenshots and screen sharing. Not a
        // guarantee: some capture paths (CGDisplayStream) still see it.
        panel.sharingType = .none
        // The window cannot be moved by its background, so it does not conflict with card dragging.
        panel.isMovableByWindowBackground = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 420, height: 340)
        // The position and size are remembered persistently.
        panel.setFrameAutosaveName("PastePanel")

        let hosting = NSHostingView(rootView: PanelView(model: viewModel))
        hosting.wantsLayer = true
        hosting.layer?.cornerRadius = 14
        hosting.layer?.masksToBounds = true
        panel.contentView = hosting
        panel.viewModel = viewModel

        viewModel.onPaste = { [weak self] item, revealed in
            guard let self else { return }
            let target = previousApp
            hide()
            paster.paste(item, into: target, revealed: revealed)
        }
        viewModel.onCopy = { [weak self] item, revealed in
            self?.paster.copy(item, revealed: revealed)
        }
        viewModel.onClose = { [weak self] in self?.hide() }
        viewModel.onRefocus = { [weak self] in
            // The Touch ID prompt takes key status; give it back to a visible panel.
            guard let self, panel.isVisible else { return }
            panel.makeKeyAndOrderFront(nil)
        }

        // With "Require Touch ID to open" on, close the panel when the session locks.
        NotificationCenter.default.addObserver(
            forName: .securitySessionLocked, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                if Defaults[.requireAuthToOpen] { self?.hide() }
            }
        }

        // Refresh the open panel when the history changes externally (pruning/clearing).
        NotificationCenter.default.addObserver(
            forName: .clipHistoryChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshIfVisible() }
        }
    }

    /// Refreshes the list when a new item is saved while the panel is visible,
    /// moving the selection to the newest item (the first card).
    func refreshIfVisible() {
        if panel.isVisible {
            viewModel.reload()
        }
    }

    /// Toggles the panel's visibility: hides it if shown, otherwise shows it.
    func toggle() {
        panel.isVisible ? hide() : show()
    }

    /// Selects the next pinboard when the panel is visible; otherwise does nothing.
    func showNextBoard() {
        guard panel.isVisible else { return }
        viewModel.selectNextBoard()
    }

    /// Selects the previous pinboard when the panel is visible; otherwise does nothing.
    func showPreviousBoard() {
        guard panel.isVisible else { return }
        viewModel.selectPreviousBoard()
    }

    /// Copies the selected item to the pasteboard when the panel is visible.
    func copySelected() {
        guard panel.isVisible else { return }
        viewModel.copySelected()
    }

    /// Shows the panel, asking for Touch ID first when "Require Touch ID to open"
    /// is on and the security session is locked.
    private func show() {
        guard Defaults[.requireAuthToOpen], !SecuritySession.shared.isUnlocked else {
            present(previousApp: NSWorkspace.shared.frontmostApplication)
            return
        }
        // Record the target app before the prompt can change the frontmost app.
        let target = NSWorkspace.shared.frontmostApplication
        Task {
            guard await SecuritySession.shared.unlock(reason: "open your clipboard history") else { return }
            present(previousApp: target)
        }
    }

    /// Records the target app, refreshes content, positions the panel, and shows it as key.
    /// - Parameter previousApp: The app that receives focus and pastes when the panel closes.
    private func present(previousApp: NSRunningApplication?) {
        self.previousApp = previousApp
        // Grab any fresh copy that slipped between polling intervals first.
        monitor.checkNow()
        viewModel.resetForShow()
        positionOnActiveScreen()
        panel.makeKeyAndOrderFront(nil)
        // The copy shortcut is active only while the panel is open; ⌘C copies the
        // selected item in the panel and leaves the system's normal ⌘C intact when closed.
        KeyboardShortcuts.enable(.copySelected)
        // Clicking outside the app closes the panel (the global monitor only
        // sees events in other apps; clicks inside the panel are unaffected).
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                // Clicks on the Touch ID / password prompt must not close the panel.
                guard let self, self.viewModel.editingItem == nil,
                      !SecuritySession.shared.isAuthenticating else { return }
                self.hide()
            }
        }
    }

    /// Hides the panel by ordering it out of the window list.
    private func hide() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        KeyboardShortcuts.disable(.copySelected)
        panel.orderOut(nil)
    }

    /// Positions the panel full-width along the bottom of the screen containing
    /// the cursor (Paste.app-style bottom drawer). Height stays at the user's setting.
    private func positionOnActiveScreen() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) }
            ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return }

        let height = max(panel.frame.height, panel.minSize.height)
        panel.setFrame(NSRect(x: frame.minX, y: frame.minY,
                              width: frame.width, height: height),
                       display: true)
    }
}
