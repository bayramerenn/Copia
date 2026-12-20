import AppKit
import Combine
import Defaults
import Sparkle

/// Owns Sparkle's updater: in-app update checks against the release appcast.
///
/// Copia only downloads the appcast (the list of releases) and, when the user
/// agrees, the new version. Nothing the user copied is ever sent. Checks run
/// about once a day by default, and a found update is only installed after the
/// user agrees; the checks can be turned off in Settings.
/// Builds without an update-signing key (`SUPublicEDKey` empty) never check.
@MainActor
final class UpdateController: NSObject, ObservableObject {
    /// Sparkle's updater, which shows its stages on Copia's update card
    /// (`UpdateDriver`); `nil` when this build has no update-signing key.
    private var updater: SPUUpdater?
    /// The card-based user interface the updater talks to.
    private let driver = UpdateDriver()

    /// Whether the "Check for Updates…" action can run now (false while a check
    /// is already in progress, or when updates are not set up).
    @Published private(set) var canCheckForUpdates = false

    /// Observation that mirrors Sparkle's `canCheckForUpdates` into the published property.
    private var canCheckObservation: AnyCancellable?

    /// Whether this build can update itself: it carries a public update-signing key.
    var isAvailable: Bool { updater != nil }

    /// Whether Sparkle checks for updates in the background on its own schedule.
    var automaticallyChecksForUpdates: Bool {
        get { updater?.automaticallyChecksForUpdates ?? false }
        set {
            objectWillChange.send()
            updater?.automaticallyChecksForUpdates = newValue
        }
    }

    /// Starts Sparkle if this build has an update-signing key.
    override init() {
        super.init()
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String ?? ""
        guard !key.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main,
                                 userDriver: driver, delegate: nil)
        do {
            try updater.start()
        } catch {
            NSLog("Copia: the updater could not start: \(error.localizedDescription)")
            return
        }
        self.updater = updater
        // Installs from before checks became the default may have said "no" to
        // Sparkle's old consent prompt; switch the checks on once for them.
        if !Defaults[.didEnableUpdateChecks] {
            updater.automaticallyChecksForUpdates = true
            Defaults[.didEnableUpdateChecks] = true
        }
        canCheckObservation = updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in self?.canCheckForUpdates = value }
    }

    /// Checks for updates now and shows the result on the update card, even when
    /// there is none.
    func checkForUpdates() {
        updater?.checkForUpdates()
    }
}
