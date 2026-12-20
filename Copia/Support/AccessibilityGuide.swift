import AppKit
import ApplicationServices
import Defaults

extension Notification.Name {
    /// Posted when Copia's Accessibility permission was found to be granted, so
    /// views that warn about it (the panel banner) can update.
    static let accessibilityPermissionGranted = Notification.Name("accessibilityPermissionGranted")
}

/// Helps the user give Copia the Accessibility permission it needs to paste.
///
/// Without it Copia can only copy a card to the clipboard, which looks like the
/// app is broken. So whenever pasting into the active app is chosen and the
/// permission is missing, a card in the top-right corner explains it and opens
/// the right System Settings page; it notices the grant by itself.
@MainActor
enum AccessibilityGuide {
    /// The window that shows the card; kept while it is on screen.
    private static var window: UpdateCardWindow?
    /// Checks every second, while the card is up, whether the permission arrived.
    private static var pollTimer: Timer?

    /// The name of the System Settings pane (under Privacy & Security) that holds
    /// the permission. Apple renamed it in macOS 27.0 and again in 27.3.
    static var settingsPaneName: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if version.majorVersion < 27 { return "Accessibility" }
        if version.majorVersion == 27 && version.minorVersion < 3 { return "Device Control and Data Access" }
        return "System & App Protection Override"
    }

    /// What to try when Copia is listed but still cannot paste, for this macOS.
    static var troubleshootingHint: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let choosesApps = version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3)
        return choosesApps
            ? "Already on but not working? If you chose Choose Apps, add the apps you paste into, or remove Copia with – and add it again."
            : "Already on but not working? Remove Copia with – and add it again."
    }

    /// Whether Copia may synthesize ⌘V in other apps.
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Whether the user should be told about the permission: pasting into the
    /// active app is chosen and the permission is missing.
    static var isNeeded: Bool {
        Defaults[.pasteTarget] == .activeApp && !isGranted
    }

    /// Shows the card if the permission is needed (at launch, and after a paste
    /// that could only copy). Does nothing if the card is already up.
    static func showIfNeeded() {
        guard isNeeded, window == nil else { return }
        let window = UpdateCardWindow()
        self.window = window
        window.show(UpdateCard(state: .needsAccessibility(paneName: settingsPaneName,
                                                          hint: troubleshootingHint)) { action in
            if action == .install {
                openSettings()
            } else {
                close()
            }
        }, focus: true)
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { checkForGrant() }
        }
    }

    /// Opens System Settings at Privacy & Security › Accessibility. Asking macOS
    /// first also adds Copia to that list, so the user only has to switch it on.
    static func openSettings() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: false] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Turns the card into a short confirmation once the permission is granted.
    private static func checkForGrant() {
        guard isGranted else { return }
        pollTimer?.invalidate()
        pollTimer = nil
        NotificationCenter.default.post(name: .accessibilityPermissionGranted, object: nil)
        window?.show(UpdateCard(state: .accessibilityReady) { _ in close() }, focus: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { close() }
    }

    /// Closes the card and stops checking.
    private static func close() {
        pollTimer?.invalidate()
        pollTimer = nil
        window?.close()
        window = nil
    }
}
