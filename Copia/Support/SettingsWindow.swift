import AppKit
import SwiftUI

/// Opens Copia's Settings window and makes sure the user actually sees it.
///
/// The window is created and owned here rather than through SwiftUI's
/// `Settings` scene: the scene can only be opened reliably from inside SwiftUI
/// (`SettingsLink`), not from the menu bar item, the panel's key handler or
/// other AppKit code. Copia is a menu bar agent, so macOS also does not bring
/// its windows forward on its own, and a regular window never appears over a
/// full-screen app; this window joins the current Space (including full-screen
/// Spaces) and is brought to the front every time it is shown.
@MainActor
enum SettingsWindow {
    /// The Settings window, created on first use and reused afterwards.
    private static var window: NSWindow?

    /// Shows the Settings window on the current Space and brings it to the front.
    static func show() {
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible {
            window.center()
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    /// Creates the Settings window hosting the SwiftUI `SettingsView`.
    /// - Returns: A configured window that hides instead of being released when closed.
    private static func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
        window.title = "Copia Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.isReleasedWhenClosed = false
        window.collectionBehavior.insert([.moveToActiveSpace, .fullScreenAuxiliary])
        window.setFrameAutosaveName("CopiaSettings")
        return window
    }
}
