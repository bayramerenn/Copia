import Foundation

extension Notification.Name {
    /// Posted when the clipboard history changes so an open panel can refresh.
    static let clipHistoryChanged = Notification.Name("clipHistoryChanged")
}

/// A shared holder so SwiftUI scenes (e.g. Settings) can reach the repository,
/// which is otherwise created and wired inside `AppDelegate`.
/// AppDelegate populates it at launch; SwiftUI scenes such as Settings read from it.
@MainActor
final class AppEnvironment {
    /// The process-wide shared instance.
    static let shared = AppEnvironment()

    /// The repository used for history mutations triggered from settings UI.
    var repository: ClipRepository?

    /// The backup service used by the Backup settings pane; `nil` until launch finishes.
    var backupService: BackupService?

    /// The in-app updater used by Settings and the status menu; `nil` until launch finishes.
    var updateController: UpdateController?

    /// Private initializer to enforce singleton use.
    private init() {}

    /// Broadcasts that the history changed so an open panel refreshes.
    func notifyHistoryChanged() {
        NotificationCenter.default.post(name: .clipHistoryChanged, object: nil)
    }
}
