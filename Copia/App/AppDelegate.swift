import AppKit
import Defaults
import LocalAuthentication

/// Application delegate that constructs all components and wires them together.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Polls the pasteboard and captures new clips.
    private var monitor: ClipboardMonitor!
    /// Owns the floating panel that displays the clipboard history.
    private var panelController: PanelController!
    /// The repository backing history storage; shared with the settings UI.
    private var repository: ClipRepository!
    /// The menu bar status item used to toggle the panel and show the menu.
    private var statusItem: NSStatusItem?
    /// Observation token for the "show in menu bar" preference.
    private var showInMenuBarObservation: Defaults.Observation?
    /// Creates encrypted backups in iCloud Drive; shared with the settings UI.
    private var backupService: BackupService?
    /// Repeating timer that attempts an unattended auto-backup every few hours.
    private var backupTimer: Timer?
    /// Whether a backup is running in the background, so two never overlap.
    private var isBackingUp = false
    /// Observer token for `.securitySessionUnlocked`, used to back up locked items.
    private var unlockObserver: NSObjectProtocol?

    /// Sets up the database, stores, monitor, hotkey, updater, and status item once the app finishes launching.
    /// As the unit tests' host app it sets nothing up and returns at once.
    ///
    /// Enforces a single running instance. A startup failure is logged and shown
    /// to the user, and the app quits instead of running half set up.
    /// - Parameter notification: The launch notification sent by AppKit.
    func applicationDidFinishLaunching(_ notification: Notification) {
        // As the unit tests' host app, set nothing up: no database, clipboard
        // monitor, hotkeys, panel, backups, login item or prompts. The tests build
        // their own in-memory stores and must never touch the real data. This runs
        // before the single-instance guard, which would otherwise quit the test host
        // whenever the installed Copia (same bundle id) is running.
        if Self.isRunningUnitTests { return }
        // Single-instance guard: quit if another copy with the same bundle id is running.
        let bundleId = Bundle.main.bundleIdentifier ?? ""
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
            .filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        if !others.isEmpty {
            NSApp.terminate(nil)
            return
        }
        do {
            let queue = try AppDatabase.makeQueue()
            let repository = ClipRepository(queue: queue)
            self.repository = repository
            AppEnvironment.shared.repository = repository
            let blobStore = try BlobStore()
            // Clear thumbnail files a crash may have left behind, off the main thread.
            Task.detached(priority: .utility) { ThumbnailStore.sweepLeftovers() }
            let reader = PasteboardReader(blobStore: blobStore)
            let vault = try SecureVault()
            let backupService = BackupService(repository: repository, vault: vault)
            self.backupService = backupService
            AppEnvironment.shared.backupService = backupService
            // Before Sparkle starts: it tells a fresh install from an update.
            WhatsNew.showIfUpdated()
            AppEnvironment.shared.updateController = UpdateController()

            monitor = ClipboardMonitor(reader: reader, repository: repository)
            let paster = Paster(monitor: monitor, repository: repository)
            panelController = PanelController(repository: repository, vault: vault,
                                              paster: paster, monitor: monitor)

            monitor.onNewItem = { [weak self] in
                // Cheap pruning after each capture (a single DELETE + blob cleanup).
                self?.pruneHistory()
                self?.panelController.refreshIfVisible()
            }
            monitor.start()
            HotkeyManager.setUp(
                onToggle: { [weak self] in self?.panelController.toggle() },
                onNextBoard: { [weak self] in self?.panelController.showNextBoard() },
                onPreviousBoard: { [weak self] in self?.panelController.showPreviousBoard() },
                onCopySelected: { [weak self] in self?.panelController.copySelected() }
            )
            observeMenuBarPreference()
            // Sync with settings at launch: login item + prune old items.
            // A fresh install gets the welcome window (shortcut, paste permission,
            // open at login); later launches get the permission card if it is missing.
            let welcomed = WelcomeWindow.showOnFirstLaunch()
            LoginItemManager.setEnabled(Defaults[.openAtLogin])
            // Without Accessibility permission Copia can only copy, which looks broken.
            if !welcomed { AccessibilityGuide.showIfNeeded() }
            pruneHistory()
            startAutoBackup()
        } catch {
            NSLog("Copia: startup error: \(error)")
            reportStartupFailure(error)
        }
    }

    /// Whether this process is the host app of an XCTest run (the `CopiaTests`
    /// bundle is injected into it). Checks the environment variables Xcode sets for
    /// a test run and, as a fallback, whether the XCTest runtime is loaded.
    nonisolated static var isRunningUnitTests: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["XCTestConfigurationFilePath"] != nil
            || environment["XCTestBundlePath"] != nil
            || environment["XCTestSessionIdentifier"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    /// Tells the user that Copia could not start, then quits.
    ///
    /// Without this a failed start only logged the error: the menu bar icon still
    /// appeared, but nothing was captured and the panel never opened.
    /// - Parameter error: The error that stopped the start; its description must
    ///   not contain clipboard content (database and file errors do not).
    private func reportStartupFailure(_ error: Error) {
        let dataFolder = try? AppDatabase.supportDirectory()
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Copia could not start"
        alert.informativeText = error.localizedDescription
            + "\n\nYour clipboard history is not being saved. Copia keeps its data in:\n"
            + (dataFolder?.path ?? "~/Library/Application Support/Copia")
        alert.addButton(withTitle: "Quit")
        if dataFolder != nil {
            alert.addButton(withTitle: "Show Data Folder")
        }
        NSApp.activate()
        if alert.runModal() == .alertSecondButtonReturn, let dataFolder {
            NSWorkspace.shared.activateFileViewerSelecting([dataFolder])
        }
        NSApp.terminate(nil)
    }

    /// Opens the panel when the app is launched again while already running
    /// (e.g. from Finder or Spotlight), so it stays reachable even with the
    /// menu bar icon hidden.
    /// - Parameters:
    ///   - sender: The application object.
    ///   - flag: Whether the app has visible windows.
    /// - Returns: `false`, since the panel is shown here instead of a default window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panelController?.toggle()
        return false
    }

    /// Prunes old (non-pinned) items according to the retention preference.
    private func pruneHistory() {
        try? repository?.prune(olderThan: Defaults[.historyRetention].maxAge)
    }

    // MARK: Auto-backup

    /// The minimum interval between two automatic backups (6 hours).
    private static let autoBackupInterval: TimeInterval = 6 * 60 * 60
    /// How often the unattended backup check runs (hourly, so a backup is made
    /// soon after the minimum interval has passed).
    private static let autoBackupCheckInterval: TimeInterval = 60 * 60

    /// Starts the auto-backup machinery: an immediate unattended attempt, a
    /// repeating timer, and an observer that backs up (including locked items)
    /// right after the user unlocks with Touch ID.
    private func startAutoBackup() {
        setUpEscrowKeyIfNeeded()
        unlockObserver = NotificationCenter.default.addObserver(
            forName: .securitySessionUnlocked, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.createMissingEscrow(context: SecuritySession.shared.context)
                self?.runAutoBackup(context: SecuritySession.shared.context)
            }
        }
        let timer = Timer(timeInterval: Self.autoBackupCheckInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.runUnattendedAutoBackup()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        backupTimer = timer
        runUnattendedAutoBackup()
    }

    /// Attempts an auto-backup without Touch ID; skipped when locked items exist,
    /// since those can only be backed up after the user unlocks.
    private func runUnattendedAutoBackup() {
        guard let backupService, autoBackupIsDue() else { return }
        do {
            guard try !backupService.needsAuthentication() else { return }
        } catch {
            NSLog("Copia: backup failed: \(error)")
            return
        }
        runAutoBackup(context: nil)
    }

    /// Whether an auto-backup should run now: a backup password is stored,
    /// iCloud Drive is available, and the last backup is at least 24 hours old.
    /// - Returns: `true` if all auto-backup preconditions hold.
    private func autoBackupIsDue() -> Bool {
        guard BackupPasswordStore.load() != nil,
              BackupService.backupDirectory() != nil else { return false }
        if let last = Defaults[.lastBackupAt],
           Date().timeIntervalSince(last) < Self.autoBackupInterval {
            return false
        }
        return true
    }

    /// Creates the backup escrow key for a backup password set before escrow
    /// copies existed. Needs no prompt: the password is in the keychain.
    private func setUpEscrowKeyIfNeeded() {
        guard !BackupEscrow.isConfigured, let password = BackupPasswordStore.load() else { return }
        do {
            try repository?.clearAllEscrow()
            try BackupEscrow.create(password: password)
        } catch {
            NSLog("Copia: escrow key setup failed: \(error)")
        }
    }

    /// Creates escrow copies for locked items that lack one, using the context of
    /// a Touch ID unlock that just happened. After this, backups need no Touch ID.
    /// - Parameter context: The authenticated context, or `nil` to do nothing.
    private func createMissingEscrow(context: LAContext?) {
        guard let context, let backupService else { return }
        do {
            try backupService.createMissingEscrow(context: context)
        } catch {
            NSLog("Copia: creating escrow copies failed: \(error)")
        }
    }

    /// Runs an auto-backup if one is due, recording the time on success.
    /// The work (key derivation, encryption, file writes) runs off the main thread
    /// so the panel stays responsive. Never prompts the user; failures are only logged.
    /// - Parameter context: An authenticated context for including locked items, or `nil`.
    private func runAutoBackup(context: LAContext?) {
        guard !isBackingUp, let backupService, autoBackupIsDue(),
              let password = BackupPasswordStore.load() else { return }
        isBackingUp = true
        let previousFingerprint = Defaults[.lastBackupFingerprint]
        // LAContext is not Sendable, but it is only read by the vault while this
        // single background job runs.
        nonisolated(unsafe) let context = context
        Task.detached(priority: .utility) { [weak self] in
            var result: BackupResult?
            do {
                result = try backupService.backup(password: password, context: context,
                                                  previousFingerprint: previousFingerprint)
            } catch {
                NSLog("Copia: backup failed: \(error)")
            }
            await MainActor.run {
                // A skipped backup (nothing changed) keeps the last backup date, so the
                // next check still runs within the usual interval.
                if let result, result.url != nil {
                    Defaults[.lastBackupAt] = Date()
                    Defaults[.lastBackupFingerprint] = result.fingerprint
                }
                self?.isBackingUp = false
            }
        }
    }

    // MARK: Show in Menu Bar

    /// Observes the "Show in Menu Bar" preference and adds/removes the status item accordingly.
    private func observeMenuBarPreference() {
        showInMenuBarObservation = Defaults.observe(.showInMenuBar) { [weak self] change in
            self?.applyMenuBarVisibility(change.newValue)
        }
        applyMenuBarVisibility(Defaults[.showInMenuBar])
    }

    /// Creates or removes the menu bar status item to match the requested visibility.
    /// The global hotkey and the in-panel Settings remain accessible either way,
    /// so the user is never locked out even when the icon is hidden.
    /// - Parameter visible: Whether the status item should be shown.
    private func applyMenuBarVisibility(_ visible: Bool) {
        if visible {
            guard statusItem == nil else { return }
            setUpStatusItem()
        } else if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    // MARK: Menu bar status item

    /// Creates the menu bar status item and configures its icon and click handling.
    ///
    /// The icon is the `MenuBarIcon` template image (a one-color silhouette of the
    /// app icon), so macOS tints it for light and dark menu bars. If the asset is
    /// missing, the `doc.on.clipboard` system symbol is used instead.
    ///
    /// Left-click toggles the panel; right-click shows the status menu (Settings, Check for Updates when available, Quit).
    private func setUpStatusItem() {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.statusItem = statusItem
        if let button = statusItem.button {
            let icon = NSImage(named: "MenuBarIcon")
                ?? NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)
            icon?.isTemplate = true
            icon?.accessibilityDescription = "Copia"
            button.image = icon
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    /// Handles clicks on the status item: right-click shows the menu, left-click toggles the panel.
    @objc private func statusItemClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
        } else {
            panelController.toggle()
        }
    }

    /// Builds and displays the status item's menu (Settings, "Check for Updates…" when this build
    /// can update itself, Quit), then detaches it so left-click keeps working.
    private func showStatusMenu() {
        let menu = NSMenu()
        let settings = NSMenuItem(title: "Settings…",
                                  action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        let welcome = NSMenuItem(title: "Welcome…", action: #selector(showWelcome), keyEquivalent: "")
        welcome.target = self
        menu.addItem(welcome)
        if AppEnvironment.shared.updateController?.isAvailable == true {
            let updates = NSMenuItem(title: "Check for Updates…",
                                     action: #selector(checkForUpdates), keyEquivalent: "")
            updates.target = self
            menu.addItem(updates)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Copia",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        // Temporary menu assignment: removed once the menu closes so left-click keeps working.
        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    /// Opens the Settings window on the current Space and brings it to the front.
    @objc private func openSettings() {
        SettingsWindow.show()
    }

    /// Opens the welcome window again (status menu action).
    @objc private func showWelcome() {
        WelcomeWindow.show()
    }

    /// Checks for a new Copia version now (status menu action).
    @objc private func checkForUpdates() {
        AppEnvironment.shared.updateController?.checkForUpdates()
    }
}
