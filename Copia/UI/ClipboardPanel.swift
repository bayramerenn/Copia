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

    /// Observers of the panel being moved and of the end of a live resize.
    private var frameObservers: [NSObjectProtocol] = []
    /// True while Copia itself places the panel, so that move is not taken as the user's.
    private var isPlacingPanel = false
    /// Saves the user's position shortly after the last move event of a drag.
    private var pendingFrameSave: DispatchWorkItem?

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
            contentRect: NSRect(x: 0, y: 0, width: 900, height: Self.defaultHeight),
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
        panel.minSize = Self.minimumSize
        // The user's position and size are remembered in `Defaults[.panelFrame]`.
        for name in [NSWindow.didMoveNotification, NSWindow.didEndLiveResizeNotification] {
            frameObservers.append(NotificationCenter.default.addObserver(
                forName: name, object: panel, queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleFrameSave() }
            })
        }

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

    /// The smallest size the user can shrink the panel to.
    static let minimumSize = NSSize(width: 380, height: 260)

    /// The panel's height until the user resizes it (full width along the bottom).
    static let defaultHeight: CGFloat = 328

    /// Places the panel before it is shown: where the user last left it (kept
    /// within its screen, see `movableArea(of:)`), or, until the user has moved or
    /// resized it, full width along the bottom edge of the screen with the cursor,
    /// `defaultHeight` tall (Paste.app-style bottom drawer).
    private func positionOnActiveScreen() {
        isPlacingPanel = true
        defer { isPlacingPanel = false }
        if let saved = Defaults[.panelFrame].map(NSRectFromString), saved.width > 0, saved.height > 0 {
            // The screen the panel was left on, or the active one if that display is gone.
            let screen = Self.screen(containing: saved) ?? activeScreen()
            guard let screen else { return }
            panel.setFrame(Self.clamp(saved, to: Self.movableArea(of: screen)), display: true)
            return
        }
        guard let screen = activeScreen() else { return }
        let area = Self.movableArea(of: screen)
        let height = min(Self.defaultHeight, area.height)
        panel.setFrame(NSRect(x: area.minX, y: area.minY,
                              width: area.width, height: height),
                       display: true)
    }

    /// Waits until the user's drag or resize has settled (move events arrive
    /// throughout a drag), then keeps the panel on screen and saves where it is.
    /// Moves made by Copia itself, and moves while the panel is hidden, are ignored.
    private func scheduleFrameSave() {
        guard !isPlacingPanel, panel.isVisible else { return }
        pendingFrameSave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.userChangedFrame() }
        }
        pendingFrameSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    /// Keeps the panel on screen after the user moved or resized it, and remembers
    /// the result for the next time it opens. Waits while the mouse button is still
    /// down, since the drag is not over yet.
    private func userChangedFrame() {
        guard panel.isVisible else { return }
        if NSEvent.pressedMouseButtons & 1 != 0 { return scheduleFrameSave() }
        guard let screen = Self.screen(containing: panel.frame) ?? activeScreen() else { return }
        let fitted = Self.clamp(panel.frame, to: Self.movableArea(of: screen))
        if fitted != panel.frame {
            isPlacingPanel = true
            panel.setFrame(fitted, display: true, animate: true)
            isPlacingPanel = false
        }
        Defaults[.panelFrame] = NSStringFromRect(fitted)
    }

    /// The screen under the mouse cursor, or the main screen.
    /// - Returns: The screen to open the panel on by default.
    private func activeScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    }

    /// The area the user may move the panel within: the whole screen up to the
    /// bottom and side edges (the panel may cover the Dock), and up to the menu bar
    /// at the top.
    /// - Parameter screen: The screen the panel is on.
    /// - Returns: The allowed area in screen coordinates.
    static func movableArea(of screen: NSScreen) -> NSRect {
        let full = screen.frame
        return NSRect(x: full.minX, y: full.minY,
                      width: full.width, height: screen.visibleFrame.maxY - full.minY)
    }

    /// The screen showing the largest part of a frame.
    /// - Parameter frame: A window frame in screen coordinates.
    /// - Returns: The screen with the largest overlap, or `nil` if the frame is on no screen.
    private static func screen(containing frame: NSRect) -> NSScreen? {
        var best: NSScreen?
        var bestArea: CGFloat = 0
        for screen in NSScreen.screens {
            let overlap = screen.frame.intersection(frame)
            guard !overlap.isNull else { continue }
            let area: CGFloat = overlap.width * overlap.height
            if area > bestArea {
                best = screen
                bestArea = area
            }
        }
        return best
    }

    /// Shrinks a frame to fit an area if needed and moves it fully inside it.
    /// - Parameters:
    ///   - frame: The frame to fit.
    ///   - visible: The area it must stay in (a screen's visible frame).
    /// - Returns: The fitted frame.
    static func clamp(_ frame: NSRect, to visible: NSRect) -> NSRect {
        let width = min(max(frame.width, minimumSize.width), visible.width)
        let height = min(max(frame.height, minimumSize.height), visible.height)
        let x = min(max(frame.minX, visible.minX), visible.maxX - width)
        let y = min(max(frame.minY, visible.minY), visible.maxY - height)
        return NSRect(x: x, y: y, width: width, height: height)
    }

    /// Forgets the user's panel position, so it opens along the bottom of the
    /// screen again.
    static func resetPosition() {
        Defaults[.panelFrame] = nil
    }
}
