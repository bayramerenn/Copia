import SwiftUI

/// The SwiftUI app entry point; provides only the Settings scene since the app runs as a menu bar agent.
@main
struct CopiaApp: App {
    /// Bridges the AppKit `AppDelegate` into the SwiftUI app lifecycle.
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    /// The app's scene graph, exposing the Settings window.
    var body: some Scene {
        // The menu bar icon is managed in AppDelegate via NSStatusItem
        // (left-click opens the panel, right-click shows the menu).
        Settings {
            SettingsView()
        }
        .commands {
            // Route the app menu's "Settings…" (⌘,) to Copia's own Settings window,
            // which opens reliably on the current Space; the scene's default does not.
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { SettingsWindow.show() }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
