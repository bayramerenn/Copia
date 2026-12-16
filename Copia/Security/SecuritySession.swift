import AppKit
import Defaults
import LocalAuthentication
import Observation

extension Notification.Name {
    /// Posted when the security session locks, so decrypted content can be dropped.
    static let securitySessionLocked = Notification.Name("securitySessionLocked")
    /// Posted right after the user successfully unlocks the security session
    /// (Touch ID or password), e.g. so an auto-backup that includes locked items can run.
    static let securitySessionUnlocked = Notification.Name("securitySessionUnlocked")
}

/// Tracks whether the user has recently authenticated (Touch ID or password).
///
/// One successful authentication unlocks the session for the duration chosen in
/// Settings; during that window locked clips can be revealed and pasted, and the
/// panel opens without asking again. The session locks early when the screen
/// locks, the screensaver starts, or the Mac goes to sleep.
@MainActor
@Observable
final class SecuritySession {
    /// The process-wide shared session.
    static let shared = SecuritySession()

    /// Whether the user is currently authenticated.
    private(set) var isUnlocked = false
    /// Whether an authentication prompt is currently on screen. The panel uses
    /// this to ignore clicks that land on the system prompt.
    private(set) var isAuthenticating = false

    /// The authenticated context, passed to the vault so the Secure Enclave key
    /// can be used without prompting again. `nil` while locked.
    @ObservationIgnored private(set) var context: LAContext?
    /// The pending automatic relock.
    @ObservationIgnored private var relockTask: Task<Void, Never>?
    /// Observer tokens for system lock/sleep notifications.
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// Private initializer to enforce singleton use; subscribes to system lock events.
    private init() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification,
                     NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            observers.append(workspace.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { SecuritySession.shared.lock() }
            })
        }
        let distributed = DistributedNotificationCenter.default()
        for name in ["com.apple.screenIsLocked", "com.apple.screensaver.didstart"] {
            observers.append(distributed.addObserver(
                forName: Notification.Name(name), object: nil, queue: .main
            ) { _ in
                MainActor.assumeIsolated { SecuritySession.shared.lock() }
            })
        }
    }

    /// Whether this Mac can authenticate the user at all (Touch ID or password).
    var canAuthenticate: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    /// Unlocks the session, prompting for Touch ID (or the login password) if it
    /// is not already unlocked. Posts `.securitySessionUnlocked` after a
    /// successful prompt (not when the session was already unlocked).
    /// - Parameter reason: Completes the system prompt's sentence "Copia is trying to …".
    /// - Returns: `true` if the session is unlocked when the call returns.
    @discardableResult
    func unlock(reason: String) async -> Bool {
        if isUnlocked { return true }
        if isAuthenticating { return false }
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) else { return false }

        isAuthenticating = true
        defer { isAuthenticating = false }
        do {
            guard try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                   localizedReason: reason) else { return false }
        } catch {
            return false
        }
        self.context = context
        isUnlocked = true
        scheduleRelock()
        NotificationCenter.default.post(name: .securitySessionUnlocked, object: nil)
        return true
    }

    /// Locks the session immediately and tells listeners to drop decrypted content.
    func lock() {
        relockTask?.cancel()
        relockTask = nil
        context?.invalidate()
        context = nil
        guard isUnlocked else { return }
        isUnlocked = false
        NotificationCenter.default.post(name: .securitySessionLocked, object: nil)
    }

    /// Schedules the automatic relock after the configured unlock duration.
    private func scheduleRelock() {
        relockTask?.cancel()
        let seconds = Defaults[.unlockDuration].seconds
        relockTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.lock()
        }
    }
}
