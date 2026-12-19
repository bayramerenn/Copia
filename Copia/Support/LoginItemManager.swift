import AppKit
import Defaults
import Foundation
import ServiceManagement

/// Manages the app's "open at login" state via `SMAppService.mainApp`.
enum LoginItemManager {
    /// Registers or unregisters the login item to match the requested state.
    /// May emit warnings when running from Xcode; errors are logged and swallowed.
    /// - Parameter enabled: `true` to launch at login, `false` to disable.
    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            NSLog("Copia: failed to apply the open-at-login setting: \(error)")
        }
    }

    /// Asks once, on the first launch, whether Copia should launch at login, and
    /// stores the answer in `openAtLogin`. Skipped when the choice is already
    /// known: the setting was changed in Settings, or an earlier version of Copia
    /// already registered the login item.
    @MainActor
    static func askOnFirstLaunchIfNeeded() {
        guard !Defaults[.didAskOpenAtLogin] else { return }
        Defaults[.didAskOpenAtLogin] = true
        // Look only at values the user stored: Defaults registers its default values,
        // so `UserDefaults.object(forKey:)` is never nil for a declared key.
        let stored = Bundle.main.bundleIdentifier
            .flatMap { UserDefaults.standard.persistentDomain(forName: $0) }
        let alreadyDecided = stored?[Defaults.Keys.openAtLogin.name] != nil
            || SMAppService.mainApp.status == .enabled
        guard !alreadyDecided else { return }

        let alert = NSAlert()
        alert.messageText = "Open Copia at login?"
        alert.informativeText = "Copia can only save what you copy while it is running. You can change this later in Settings."
        alert.addButton(withTitle: "Open at Login")
        alert.addButton(withTitle: "Not Now")
        NSApp.activate()
        Defaults[.openAtLogin] = alert.runModal() == .alertFirstButtonReturn
    }
}
