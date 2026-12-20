import AppKit
import CryptoKit
import Defaults
import KeyboardShortcuts
import LocalAuthentication
import SwiftUI
import UniformTypeIdentifiers

/// The sections shown in the settings window's sidebar.
private enum SettingsSection: String, CaseIterable, Identifiable {
    /// The general settings pane.
    case general
    /// The privacy settings pane.
    case privacy
    /// The security (Touch ID and locked items) settings pane.
    case security
    /// The iCloud Drive backup and restore pane.
    case backup
    /// The keyboard shortcuts pane.
    case shortcuts

    /// The stable identifier used by SwiftUI lists.
    var id: String { rawValue }

    /// The sidebar label shown to the user.
    var title: String {
        switch self {
        case .general: return "General"
        case .privacy: return "Privacy"
        case .security: return "Security"
        case .backup: return "Backup"
        case .shortcuts: return "Shortcuts"
        }
    }

    /// The SF Symbol shown next to the label in the sidebar.
    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .privacy: return "hand.raised.fill"
        case .security: return "lock.shield"
        case .backup: return "externaldrive.badge.icloud"
        case .shortcuts: return "keyboard"
        }
    }
}

/// Settings window with a sidebar on the left and the selected pane on the right.
struct SettingsView: View {
    /// The currently selected sidebar section.
    @State private var selection: SettingsSection = .general

    /// Renders the split-view settings window.
    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selection) { section in
                Label(section.title, systemImage: section.icon)
                    .tag(section)
            }
            .navigationSplitViewColumnWidth(180)
        } detail: {
            switch selection {
            case .general: GeneralSettingsView()
            case .privacy: PrivacySettingsView()
            case .security: SecuritySettingsView()
            case .backup: BackupSettingsView()
            case .shortcuts: ShortcutsSettingsView()
            }
        }
        .frame(width: 640, height: 480)
    }
}

// MARK: - General

/// General pane: lifecycle, paste behavior, and history retention.
struct GeneralSettingsView: View {
    /// Whether the app launches at login.
    @Default(.openAtLogin) private var openAtLogin
    /// Whether the menu bar icon is shown.
    @Default(.showInMenuBar) private var showInMenuBar
    /// Where an activated item is pasted.
    @Default(.pasteTarget) private var pasteTarget
    /// Whether formatting is always stripped on paste.
    @Default(.alwaysPlainText) private var alwaysPlainText
    /// Whether a sound plays on a successful paste.
    @Default(.soundEffects) private var soundEffects
    /// How long history is retained.
    @Default(.historyRetention) private var historyRetention

    /// Whether the erase-history confirmation alert is shown.
    @State private var showEraseConfirm = false
    /// Whether pinned items are also removed when erasing.
    @State private var eraseIncludesPinned = false

    /// Renders the general settings form.
    var body: some View {
        Form {
            Section {
                Toggle("Open at login", isOn: $openAtLogin)
                    .onChange(of: openAtLogin) { _, newValue in
                        LoginItemManager.setEnabled(newValue)
                    }
                Toggle("Show in Menu Bar", isOn: $showInMenuBar)
                Button("Reset Panel Position") { PanelController.resetPosition() }
                    .help("Open the panel full width along the bottom of the screen again.")
            }

            if let updates = AppEnvironment.shared.updateController, updates.isAvailable {
                UpdatesSection(updates: updates)
            }

            Section {
                Picker("Paste", selection: $pasteTarget) {
                    Text("To active app").tag(PasteTarget.activeApp)
                    Text("To clipboard").tag(PasteTarget.clipboard)
                }
                .pickerStyle(.radioGroup)

                if pasteTarget == .activeApp && !accessibilityGranted {
                    Text("Pasting into the active app requires Accessibility permission; until granted, items are only copied to the clipboard.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button("Open Accessibility Settings…") {
                        AccessibilityGuide.openSettings()
                        AccessibilityGuide.showIfNeeded()
                    }
                }

                Toggle("Always paste as Plain Text", isOn: $alwaysPlainText)
                Toggle("Sound effects", isOn: $soundEffects)
            }

            Section {
                Picker("Keep History", selection: $historyRetention) {
                    Text("Day").tag(HistoryRetention.day)
                    Text("Week").tag(HistoryRetention.week)
                    Text("Month").tag(HistoryRetention.month)
                    Text("Year").tag(HistoryRetention.year)
                    Text("Forever").tag(HistoryRetention.forever)
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("Items older than this are deleted automatically. Pinned items and items on a board are never deleted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Erase History…", role: .destructive) {
                        eraseIncludesPinned = false
                        showEraseConfirm = true
                    }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Erase all clipboard history? This cannot be undone.",
                            isPresented: $showEraseConfirm, titleVisibility: .visible) {
            Button("Keep pinned and board items, erase the rest", role: .destructive) {
                eraseHistory(includingKept: false)
            }
            Button("Erase everything, including pinned and board items", role: .destructive) {
                eraseHistory(includingKept: true)
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    /// Whether Accessibility permission is currently granted.
    private var accessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    /// Erases history and refreshes an open panel.
    /// - Parameter includingKept: Whether pinned and board items are also removed.
    private func eraseHistory(includingKept: Bool) {
        try? AppEnvironment.shared.repository?.deleteAll(includingKept: includingKept)
        AppEnvironment.shared.notifyHistoryChanged()
    }
}

// MARK: - Security

/// Security pane: Touch ID app lock, unlock duration, and locked-item behavior.
struct SecuritySettingsView: View {
    /// Whether opening the panel requires Touch ID.
    @Default(.requireAuthToOpen) private var requireAuthToOpen
    /// How long one authentication keeps the session unlocked.
    @Default(.unlockDuration) private var unlockDuration
    /// Whether the pasteboard is cleared after a locked item is pasted.
    @Default(.clearLockedPaste) private var clearLockedPaste

    /// A binding for the app-lock toggle. Turning it on is free; turning it off
    /// needs Touch ID, so someone at an unlocked Mac cannot simply disable it.
    private var requireAuthBinding: Binding<Bool> {
        Binding(
            get: { requireAuthToOpen },
            set: { newValue in
                guard !newValue else {
                    requireAuthToOpen = true
                    return
                }
                Task {
                    if await SecuritySession.shared.unlock(reason: "turn off the Touch ID lock") {
                        requireAuthToOpen = false
                    }
                }
            }
        )
    }

    /// Renders the security form.
    var body: some View {
        Form {
            Section {
                Toggle("Require Touch ID to open Copia", isOn: requireAuthBinding)
                    .disabled(!SecuritySession.shared.canAuthenticate)
                Picker("Stay unlocked for", selection: $unlockDuration) {
                    Text("1 minute").tag(UnlockDuration.oneMinute)
                    Text("5 minutes").tag(UnlockDuration.fiveMinutes)
                    Text("15 minutes").tag(UnlockDuration.fifteenMinutes)
                }
            } footer: {
                Text("After you unlock with Touch ID or your password, Copia stays unlocked for this long. It locks right away when the screen locks or the Mac sleeps.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("Clear the clipboard 60 seconds after pasting a locked item",
                       isOn: $clearLockedPaste)
            } header: {
                Text("Locked Items")
            } footer: {
                Text(lockedItemsFooter)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// Explains how locked items are protected on this Mac.
    private var lockedItemsFooter: String {
        let storage = SecureEnclave.isAvailable
            ? "The key lives in this Mac's Secure Enclave and only works on this Mac, so locked items cannot be moved to another Mac or restored from a backup on a different machine."
            : "This Mac has no Secure Enclave, so the key is kept in your login keychain."
        return "Lock an item with ⌘L or its menu, or drop it on a secure board. Locked items are encrypted on disk, left out of search, and need Touch ID to reveal or paste. " + storage
    }
}

// MARK: - Backup

/// Backup pane: backup password, manual backup, Finder shortcut, and restore.
struct BackupSettingsView: View {
    /// When the last successful backup finished; `nil` if never.
    @Default(.lastBackupAt) private var lastBackupAt

    /// Whether a backup password is stored in the keychain.
    @State private var hasPassword = false
    /// The backup folder in iCloud Drive, or `nil` if iCloud Drive is unavailable.
    @State private var backupDirectory: URL?
    /// Whether the set/change password sheet is shown.
    @State private var showPasswordSheet = false
    /// Whether the restore password sheet is shown.
    @State private var showRestoreSheet = false
    /// The backup file chosen for restore.
    @State private var restoreURL: URL?
    /// Whether a backup or restore is currently running.
    @State private var isWorking = false
    /// The result of the last manual backup or restore, shown under the buttons.
    @State private var statusMessage: String?

    /// The shared backup service, if launch finished successfully.
    private var service: BackupService? { AppEnvironment.shared.backupService }

    /// Whether iCloud Drive is available for backups.
    private var iCloudAvailable: Bool { backupDirectory != nil }

    /// Renders the backup form.
    var body: some View {
        Form {
            Section {
                if hasPassword {
                    HStack {
                        Label("Backup password is set", systemImage: "checkmark.seal.fill")
                        Spacer()
                        Button("Change…") { changePassword() }
                        Button("Remove", role: .destructive) { removePassword() }
                    }
                } else {
                    HStack {
                        Text("No backup password")
                        Spacer()
                        Button("Set Backup Password…") { showPasswordSheet = true }
                    }
                }
            } header: {
                Text("Password")
            } footer: {
                if !iCloudAvailable {
                    Text("Backups need iCloud Drive. Turn on iCloud Drive in System Settings › Apple Account › iCloud.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .disabled(!iCloudAvailable)

            Section {
                LabeledContent("Last backup", value: lastBackupText)
                HStack {
                    Button("Back Up Now") { backUpNow() }
                        .disabled(!iCloudAvailable || !hasPassword || isWorking || service == nil)
                    Button("Show in Finder") { showInFinder() }
                        .disabled(!iCloudAvailable)
                    Spacer()
                    Button("Restore from Backup…") { chooseRestoreFile() }
                        .disabled(isWorking || service == nil)
                }
                if isWorking {
                    ProgressView().controlSize(.small)
                }
                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } footer: {
                Text("Copia backs up at most every 6 hours to iCloud Drive › Copia Backups, encrypted with your backup password. Locked items are included without Touch ID: each keeps a second copy that only your backup password can open. No new backup is made when nothing has changed. Backups from the last 24 hours are all kept; older ones are thinned to one per day for 7 days.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refreshState)
        .sheet(isPresented: $showPasswordSheet) {
            BackupPasswordSheet(isChange: hasPassword) { password in
                savePassword(password)
            }
        }
        .sheet(isPresented: $showRestoreSheet) {
            RestorePasswordSheet(fileName: restoreURL?.lastPathComponent ?? "") { password in
                restore(password: password)
            }
        }
    }

    /// The "Last backup" value: a relative date, or "Never".
    private var lastBackupText: String {
        guard let lastBackupAt else { return "Never" }
        return lastBackupAt.formatted(.relative(presentation: .named))
    }

    /// Re-reads the password presence and iCloud Drive availability.
    private func refreshState() {
        hasPassword = BackupPasswordStore.load() != nil
        backupDirectory = BackupService.backupDirectory()
    }

    /// Asks for Touch ID, then opens the sheet to change the backup password.
    private func changePassword() {
        Task {
            guard await SecuritySession.shared.unlock(reason: "change the backup password") else { return }
            showPasswordSheet = true
        }
    }

    /// Saves a new or changed backup password and sets up the escrow key, so
    /// backups can include locked items without Touch ID. A changed password
    /// re-wraps the existing escrow key; existing escrow copies stay valid.
    /// Locked items without an escrow copy get one after a single Touch ID prompt.
    /// - Parameter password: The new backup password.
    private func savePassword(_ password: String) {
        let oldPassword = BackupPasswordStore.load()
        guard BackupPasswordStore.save(password) else {
            statusMessage = "Could not save the backup password to the keychain."
            return
        }
        do {
            if let oldPassword, BackupEscrow.isConfigured {
                try BackupEscrow.rewrap(oldPassword: oldPassword, newPassword: password)
            } else {
                try AppEnvironment.shared.repository?.clearAllEscrow()
                try BackupEscrow.create(password: password)
            }
        } catch {
            statusMessage = error.localizedDescription
            refreshState()
            return
        }
        statusMessage = "Backup password saved."
        refreshState()
        prepareLockedItems()
    }

    /// Creates escrow copies for locked items that lack one; asks for Touch ID once.
    private func prepareLockedItems() {
        guard let service, (try? service.needsAuthentication()) == true else { return }
        Task {
            guard await SecuritySession.shared.unlock(reason: "prepare your locked items for automatic backups"),
                  let context = SecuritySession.shared.context else { return }
            do {
                try service.createMissingEscrow(context: context)
                statusMessage = "Backup password saved. Locked items are now backed up automatically."
            } catch {
                statusMessage = error.localizedDescription
            }
        }
    }

    /// Asks for Touch ID, then deletes the stored backup password, the escrow key
    /// and every escrow copy, which stops auto-backups.
    private func removePassword() {
        Task {
            guard await SecuritySession.shared.unlock(reason: "change the backup password") else { return }
            BackupPasswordStore.delete()
            BackupEscrow.remove()
            try? AppEnvironment.shared.repository?.clearAllEscrow()
            statusMessage = "Backup password removed. Automatic backups are off."
            refreshState()
        }
    }

    /// Runs a backup now, unless nothing changed since the last one; asks for
    /// Touch ID first when locked items still lack an escrow copy.
    private func backUpNow() {
        guard let service, let password = BackupPasswordStore.load() else { return }
        isWorking = true
        statusMessage = nil
        Task {
            defer { isWorking = false }
            do {
                var context: LAContext?
                if try service.needsAuthentication() {
                    guard await SecuritySession.shared.unlock(reason: "back up your locked items") else { return }
                    context = SecuritySession.shared.context
                    // Prepare escrow copies so the next backups need no Touch ID.
                    if let context { try service.createMissingEscrow(context: context) }
                }
                let result = try service.backup(password: password, context: context,
                                                previousFingerprint: Defaults[.lastBackupFingerprint])
                if result.url == nil {
                    statusMessage = "Already up to date: nothing changed since the last backup."
                } else {
                    lastBackupAt = Date()
                    Defaults[.lastBackupFingerprint] = result.fingerprint
                    statusMessage = "Backed up to Copia Backups."
                }
            } catch {
                statusMessage = error.localizedDescription
            }
        }
    }

    /// Reveals the backup folder in Finder, creating it first if needed.
    private func showInFinder() {
        guard let backupDirectory else { return }
        try? FileManager.default.createDirectory(at: backupDirectory,
                                                 withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([backupDirectory])
    }

    /// Lets the user pick a backup file, then asks for its password.
    private func chooseRestoreFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [UTType(filenameExtension: "copiabackup") ?? .data]
        if let backupDirectory {
            panel.directoryURL = backupDirectory
        }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        restoreURL = url
        statusMessage = nil
        showRestoreSheet = true
    }

    /// Restores the chosen backup file and refreshes an open panel.
    /// - Parameter password: The backup password entered by the user.
    private func restore(password: String) {
        guard let service, let restoreURL else { return }
        do {
            let summary = try service.restore(from: restoreURL, password: password)
            AppEnvironment.shared.notifyHistoryChanged()
            statusMessage = "Restored \(summary.items) items and \(summary.boards) boards (\(summary.skipped) already present)."
        } catch {
            statusMessage = error.localizedDescription
        }
        self.restoreURL = nil
    }
}

/// Sheet for setting or changing the backup password, with confirmation and a warning.
private struct BackupPasswordSheet: View {
    /// The minimum accepted password length.
    private static let minimumLength = 8

    /// Whether an existing password is being changed (affects the title only).
    let isChange: Bool
    /// Called with the new password when the user saves a valid one.
    let onSave: (String) -> Void

    /// Dismisses the sheet.
    @Environment(\.dismiss) private var dismiss
    /// The new password.
    @State private var password = ""
    /// The repeated password for confirmation.
    @State private var confirmation = ""

    /// A validation problem with the current input, or `nil` if it can be saved.
    private var validationMessage: String? {
        if password.count < Self.minimumLength {
            return "Use at least \(Self.minimumLength) characters."
        }
        if password != confirmation {
            return "The passwords don't match."
        }
        return nil
    }

    /// Renders the password form.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isChange ? "Change Backup Password" : "Set Backup Password")
                .font(.headline)
            SecureField("Password", text: $password)
            SecureField("Confirm password", text: $confirmation)
            if let validationMessage, !password.isEmpty {
                Text(validationMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Text("If you forget this password, locked items in your backups cannot be restored. Save it in the Passwords app.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    onSave(password)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(validationMessage != nil)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

/// Sheet asking for the password of the backup file being restored.
private struct RestorePasswordSheet: View {
    /// The name of the chosen backup file, shown for context.
    let fileName: String
    /// Called with the entered password when the user confirms.
    let onRestore: (String) -> Void

    /// Dismisses the sheet.
    @Environment(\.dismiss) private var dismiss
    /// The entered backup password.
    @State private var password = ""

    /// Renders the restore password form.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Restore from Backup")
                .font(.headline)
            Text("Enter the backup password for “\(fileName)”. Items already in Copia are skipped.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SecureField("Backup password", text: $password)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Restore") {
                    dismiss()
                    onRestore(password)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(password.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

// MARK: - Privacy

/// Privacy pane: visibility, link previews, and ignored content/applications.
struct PrivacySettingsView: View {
    /// Whether confidential (password) content is skipped.
    @Default(.ignoreConfidentialContent) private var ignoreConfidentialContent
    /// The bundle identifiers of applications whose copies are ignored.
    @Default(.ignoredAppBundleIds) private var ignoredAppBundleIds

    /// The bundle identifier selected in the ignore list (for removal).
    @State private var selectedApp: String?

    /// Renders the privacy form.
    var body: some View {
        Form {
            Section {
                toggleRow(
                    "Ignore confidential content",
                    "Don't save passwords and other sensitive data when detected.",
                    isOn: $ignoreConfidentialContent
                )
            }

            Section {
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ignore Applications")
                            .font(.headline)
                        Text("Don't save content copied from the applications below.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ignoreAppsList
                }
            }
        }
        .formStyle(.grouped)
    }

    /// Builds a toggle row with a title and secondary description.
    /// - Parameters:
    ///   - title: The primary label.
    ///   - description: The secondary explanatory text.
    ///   - isOn: The bound boolean state.
    /// - Returns: A configured toggle view.
    private func toggleRow(_ title: String, _ description: String,
                           isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    /// The ignored-applications list with add/remove controls.
    private var ignoreAppsList: some View {
        VStack(spacing: 0) {
            List(selection: $selectedApp) {
                ForEach(ignoredAppBundleIds, id: \.self) { bundleId in
                    HStack(spacing: 8) {
                        Image(nsImage: Self.icon(for: bundleId))
                            .resizable()
                            .frame(width: 20, height: 20)
                        Text(Self.name(for: bundleId))
                    }
                    .tag(bundleId)
                }
            }
            .frame(height: 120)
            .border(Color(nsColor: .separatorColor))

            HStack(spacing: 0) {
                Button(action: addApp) {
                    Image(systemName: "plus").frame(width: 24, height: 20)
                }
                Button(action: removeSelectedApp) {
                    Image(systemName: "minus").frame(width: 24, height: 20)
                }
                .disabled(selectedApp == nil)
                Spacer()
            }
            .buttonStyle(.borderless)
        }
    }

    /// Prompts for an application and adds its bundle identifier to the ignore list.
    private func addApp() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url,
              let bundle = Bundle(url: url),
              let bundleId = bundle.bundleIdentifier,
              !ignoredAppBundleIds.contains(bundleId)
        else { return }
        ignoredAppBundleIds.append(bundleId)
    }

    /// Removes the selected application from the ignore list.
    private func removeSelectedApp() {
        guard let selectedApp else { return }
        ignoredAppBundleIds.removeAll { $0 == selectedApp }
        self.selectedApp = nil
    }

    /// Returns the application icon for the given bundle identifier.
    /// - Parameter bundleId: The application's bundle identifier.
    /// - Returns: The app's icon, or a generic app icon as a fallback.
    private static func icon(for bundleId: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .application)
    }

    /// Returns the display name for the given bundle identifier.
    /// - Parameter bundleId: The application's bundle identifier.
    /// - Returns: The app's localized name, or the bundle identifier as a fallback.
    private static func name(for bundleId: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId)
        else { return bundleId }
        return FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")
    }
}

// MARK: - Shortcuts

/// Paste.app-style shortcut list: one row per action, with a KeyboardShortcuts recorder on the right.
struct ShortcutsSettingsView: View {
    /// Renders the shortcut rows grouped like Paste.app, plus a reset button.
    var body: some View {
        Form {
            Section {
                ShortcutRow(title: "Activate Copia", name: .togglePanel)
            } footer: {
                Text("No extra key is needed to copy; every ⌘C in the system is captured automatically.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                ShortcutRow(title: "Copy selected item", name: .copySelected)
            } footer: {
                Text("Copies the selected item to the clipboard without pasting while the panel is open.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                ShortcutRow(title: "Show next Pinboard", name: .showNextBoard)
                ShortcutRow(title: "Show previous Pinboard", name: .showPreviousBoard)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset shortcuts to default…") {
                        KeyboardShortcuts.reset(.togglePanel, .copySelected,
                                                .showNextBoard, .showPreviousBoard)
                        HotkeyManager.keepCopyShortcutOffWhilePanelClosed()
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// A single shortcut row: title on the left, editable recorder on the right.
private struct ShortcutRow: View {
    /// The human-readable action label shown on the left.
    let title: String
    /// The named shortcut this row records and edits.
    let name: KeyboardShortcuts.Name

    /// Renders the labeled shortcut recorder row.
    var body: some View {
        HStack {
            Text(title)
            Spacer()
            KeyboardShortcuts.Recorder(for: name) { _ in
                // Setting a shortcut registers it right away; the copy shortcut must
                // stay off while the panel is closed (Settings closes the panel).
                if name == .copySelected {
                    HotkeyManager.keepCopyShortcutOffWhilePanelClosed()
                }
            }
        }
    }
}

/// Settings rows for in-app updates: the automatic-check switch and a
/// "Check Now" button.
private struct UpdatesSection: View {
    /// The app's updater.
    @ObservedObject var updates: UpdateController

    /// Renders the updates section.
    var body: some View {
        Section {
            Toggle("Check for updates automatically", isOn: Binding(
                get: { updates.automaticallyChecksForUpdates },
                set: { updates.automaticallyChecksForUpdates = $0 }))
            Button("Check for Updates Now") { updates.checkForUpdates() }
                .disabled(!updates.canCheckForUpdates)
            Text("Copia only downloads the list of new versions. Nothing you copy is ever sent.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
