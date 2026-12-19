import AppKit
import Combine
import Sparkle

/// Owns Sparkle's updater: in-app update checks against the release appcast.
///
/// Copia only downloads the appcast (the list of releases) and, when the user
/// agrees, the new version. Nothing the user copied is ever sent. Sparkle asks
/// the user once whether to check automatically; the choice is also in Settings.
/// Builds without an update-signing key (`SUPublicEDKey` empty) never check.
@MainActor
final class UpdateController: NSObject, ObservableObject, SPUStandardUserDriverDelegate {
    /// Sparkle's controller with its standard update windows; `nil` when this
    /// build has no update-signing key.
    private var controller: SPUStandardUpdaterController?

    /// Whether the "Check for Updates…" action can run now (false while a check
    /// is already in progress, or when updates are not set up).
    @Published private(set) var canCheckForUpdates = false

    /// Observation that mirrors Sparkle's `canCheckForUpdates` into the published property.
    private var canCheckObservation: AnyCancellable?

    /// Whether this build can update itself: it carries a public update-signing key.
    var isAvailable: Bool { controller != nil }

    /// Whether Sparkle checks for updates in the background on its own schedule.
    var automaticallyChecksForUpdates: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set {
            objectWillChange.send()
            controller?.updater.automaticallyChecksForUpdates = newValue
        }
    }

    /// Starts Sparkle if this build has an update-signing key.
    override init() {
        super.init()
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        guard !key.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let controller = SPUStandardUpdaterController(
            startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        self.controller = controller
        canCheckObservation = controller.updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.canCheckForUpdates = value }
    }

    /// Checks for updates now and shows the result, even when there is none.
    func checkForUpdates() {
        // Copia is a menu bar agent; bring its update window to the front.
        NSApp.activate()
        controller?.checkForUpdates(nil)
    }

    /// Tells Sparkle that Copia, a background (menu bar) app, supports gentle
    /// reminders for updates found by scheduled checks.
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Lets Sparkle show the update window for a scheduled check, bringing Copia
    /// to the front first so the window is not hidden behind other apps.
    /// - Parameters:
    ///   - update: The update that was found.
    ///   - immediateFocus: Whether Sparkle intends to focus the window right away.
    /// - Returns: `true` so that Sparkle shows its standard update window.
    func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        NSApp.activate()
        return true
    }
}
