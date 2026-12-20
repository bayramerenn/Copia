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
}
