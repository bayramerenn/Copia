import Defaults
import Foundation

/// Where a chosen item is delivered when the user activates it.
enum PasteTarget: String, Defaults.Serializable, CaseIterable {
    /// Writes to the pasteboard, restores focus, and synthesizes Cmd+V.
    case activeApp
    /// Only copies to the pasteboard; no Cmd+V is synthesized.
    case clipboard
}

/// How long history is retained; older items are pruned.
enum HistoryRetention: String, Defaults.Serializable, CaseIterable {
    /// Items older than one day are pruned.
    case day
    /// Items older than one week are pruned.
    case week
    /// Items older than one month (30 days) are pruned.
    case month
    /// Items older than one year (365 days) are pruned.
    case year
    /// No pruning; history is kept forever.
    case forever

    /// The age cutoff in seconds; items older than this are pruned. `nil` means never.
    var maxAge: TimeInterval? {
        switch self {
        case .day: return 60 * 60 * 24
        case .week: return 60 * 60 * 24 * 7
        case .month: return 60 * 60 * 24 * 30
        case .year: return 60 * 60 * 24 * 365
        case .forever: return nil
        }
    }
}

/// How long one successful Touch ID / password authentication keeps the session unlocked.
enum UnlockDuration: String, Defaults.Serializable, CaseIterable {
    /// The session relocks one minute after unlocking.
    case oneMinute
    /// The session relocks five minutes after unlocking.
    case fiveMinutes
    /// The session relocks fifteen minutes after unlocking.
    case fifteenMinutes

    /// The unlock window in seconds.
    var seconds: Int {
        switch self {
        case .oneMinute: return 60
        case .fiveMinutes: return 5 * 60
        case .fifteenMinutes: return 15 * 60
        }
    }
}

/// App-wide user preferences persisted via the Defaults library.
extension Defaults.Keys {
    // MARK: General

    /// Whether the app launches automatically at login.
    static let openAtLogin = Key<Bool>("openAtLogin", default: true)

    /// Whether the user has been asked (or has otherwise decided) whether Copia
    /// launches at login; until then the first launch asks once.
    static let didAskOpenAtLogin = Key<Bool>("didAskOpenAtLogin", default: false)

    /// Whether the menu bar status icon is shown.
    static let showInMenuBar = Key<Bool>("showInMenuBar", default: true)

    /// Where an activated item is pasted.
    static let pasteTarget = Key<PasteTarget>("pasteTarget", default: .activeApp)

    /// Whether to always paste as plain text (stripping formatting).
    static let alwaysPlainText = Key<Bool>("alwaysPlainText", default: false)

    /// Whether to play a sound effect on a successful paste.
    static let soundEffects = Key<Bool>("soundEffects", default: false)

    /// How long clipboard history is retained. Defaults to forever: nothing is
    /// pruned automatically unless the user picks a shorter period.
    static let historyRetention = Key<HistoryRetention>("historyRetention", default: .forever)

    // MARK: Security

    /// Whether opening the panel requires Touch ID (or the login password).
    static let requireAuthToOpen = Key<Bool>("requireAuthToOpen", default: false)

    /// How long the session stays unlocked after authenticating.
    static let unlockDuration = Key<UnlockDuration>("unlockDuration", default: .fiveMinutes)

    /// Whether the pasteboard is cleared shortly after a locked item is pasted or copied.
    static let clearLockedPaste = Key<Bool>("clearLockedPaste", default: true)

    // MARK: Updates

    /// Whether automatic update checks were switched on once for installs made
    /// before they became the default (some had answered Sparkle's old consent
    /// prompt with "no").
    static let didEnableUpdateChecks = Key<Bool>("didEnableUpdateChecks", default: false)

    /// The Copia version that last ran, used to show "what's new" once after an
    /// update; `nil` before the first launch that recorded it.
    static let lastLaunchedVersion = Key<String?>("lastLaunchedVersion", default: nil)

    // MARK: Panel

    /// Where the user last left the panel (moved or resized), as `NSStringFromRect`
    /// in screen coordinates; `nil` until the user moves or resizes it, in which
    /// case the panel opens full width along the bottom of the active screen.
    static let panelFrame = Key<String?>("panelFrame", default: nil)

    // MARK: Backup

    /// When the last successful backup to iCloud Drive finished; `nil` if none has been made.
    static let lastBackupAt = Key<Date?>("lastBackupAt", default: nil)

    /// Fingerprint of the content of the last backup, used to skip a backup when
    /// nothing changed since; `nil` before the first backup.
    static let lastBackupFingerprint = Key<String?>("lastBackupFingerprint", default: nil)

    // MARK: Privacy

    /// Whether to skip content flagged as confidential (passwords).
    /// nonisolated: PasteboardReader reads this from outside the main actor.
    nonisolated static let ignoreConfidentialContent = Key<Bool>("ignoreConfidentialContent", default: true)

    /// Bundle identifiers of applications whose copied content is never stored.
    /// nonisolated: PasteboardReader reads this from outside the main actor.
    nonisolated static let ignoredAppBundleIds = Key<[String]>(
        "ignoredAppBundleIds",
        default: ["com.apple.keychainaccess", "com.apple.Passwords"]
    )
}
