import Foundation
import Observation

/// The panel's state: the displayed items and the keyboard selection.
@MainActor
@Observable
final class PanelViewModel {
    /// The data source used to fetch, search, and mutate clips and boards.
    private let repository: ClipRepository
    /// Encrypts and decrypts locked items.
    private let vault: SecureVault
    /// The Touch ID session that gates access to locked items.
    let session = SecuritySession.shared

    /// Decrypted content of locked items, keyed by item id. Filled only while the
    /// session is unlocked and emptied as soon as it locks; never written to disk.
    private(set) var revealed: [String: RevealedClip] = [:]
    /// Observer token for the session-locked notification.
    @ObservationIgnored private var lockObserver: NSObjectProtocol?

    /// The clips currently displayed in the panel, in presentation order.
    var items: [ClipItem] = []
    /// The index of the keyboard-selected item within `items`.
    var selectedIndex: Int = 0

    /// The boards (categories) created by the user.
    var boards: [Board] = []
    /// The selected board; nil = the full history (Clipboard History).
    var selectedBoardId: String? {
        didSet { reload() }
    }

    /// The search text typed while the panel is open; changing it filters the list.
    /// Only the item list is re-queried on each keystroke; boards and filter
    /// options cannot change while typing.
    var searchText: String = "" {
        didSet { reloadItems() }
    }

    /// The filter tokens in the search bar (kind / app / board).
    /// Tokens within the same category are ORed; across categories, and with the word search, they are ANDed.
    var filters: [SearchToken] = [] {
        didSet { reload() }
    }

    /// Popover contents: only values that actually exist in the DB.
    /// Updated by reload(); refreshed live as new copies arrive.
    private(set) var availableKinds: [ClipKind] = []
    private(set) var availableApps: [AppInfo] = []

    /// Adds the token to the active filters if absent, or removes it if present.
    /// - Parameter token: The filter token to toggle.
    func toggleFilter(_ token: SearchToken) {
        if let index = filters.firstIndex(of: token) {
            filters.remove(at: index)
        } else {
            filters.append(token)
        }
    }

    /// Removes the most recently added filter, if any (e.g. backspace in an
    /// empty search field).
    func removeLastFilter() {
        guard !filters.isEmpty else { return }
        filters.removeLast()
    }

    /// The search field regains focus on every increment (when the panel opens).
    var focusRequestID = 0

    /// The item whose title is being edited; the rename popover is open while this is non-nil.
    var renamingItem: ClipItem?

    /// The item being edited; the editor is open while this is non-nil.
    var editingItem: ClipItem?
    /// The working text buffer bound to the editor while editing an item.
    var editingText: String = ""
    /// The formatting (RTF/HTML) of a revealed locked rich item being edited, kept
    /// in memory because its blob on disk is encrypted; `nil` otherwise.
    var editingRichData: Data?

    /// Whether the panel shows the "pasting is off" banner: pasting into the
    /// active app is chosen but Copia has no Accessibility permission.
    var needsAccessibility = false

    /// Detects remote desktop sessions and screen sharing.
    let screenShare = ScreenShareMonitor()
    /// Whether card contents are hidden: during screen sharing or a remote session.
    /// Titles, kinds and source apps stay visible.
    var isPrivacyMode: Bool { screenShare.isScreenShared }

    /// A short error shown at the top of the panel, or nil when there is none.
    /// Set through `showError(_:)`, which clears it again after a few seconds.
    var errorMessage: String?
    /// The pending task that clears `errorMessage`; replaced when a new error is shown.
    private var errorClearTask: Task<Void, Never>?

    /// True while a layer such as a popover/sheet is open; the panel's custom
    /// keyboard capture (arrows, Return, ⌘⌫...) is disabled so keys reach the form.
    var isModalOpen = false

    /// Called when Return is pressed or a card is clicked, with the decrypted
    /// content when the item is locked.
    var onPaste: ((ClipItem, RevealedClip?) -> Void)?
    /// Called to copy the selected item to the pasteboard without pasting it, with
    /// the decrypted content when the item is locked.
    var onCopy: ((ClipItem, RevealedClip?) -> Void)?
    /// Called when Esc is pressed.
    var onClose: (() -> Void)?
    /// Called after a Touch ID prompt closes so the panel can take keyboard focus back.
    var onRefocus: (() -> Void)?

    /// Creates the view model backed by the given repository and vault.
    /// - Parameters:
    ///   - repository: The store used for all clip and board operations.
    ///   - vault: The vault used to lock and reveal items.
    init(repository: ClipRepository, vault: SecureVault) {
        self.repository = repository
        self.vault = vault
        lockObserver = NotificationCenter.default.addObserver(
            forName: .securitySessionLocked, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.revealed = [:]
                // A locked item being edited must not stay on screen once the
                // session locks (screen lock, sleep, timeout).
                self?.closeLockedEditor(reason: "The editor was closed because Copia locked. Unsaved changes were not kept.")
            }
        }
    }

    /// Reloads boards, available filter values, and the displayed items from the
    /// repository, applying the current search text and active filters. Resets
    /// the selection to the first item.
    func reload() {
        boards = (try? repository.fetchBoards()) ?? []
        availableKinds = (try? repository.distinctKinds()) ?? []
        availableApps = ((try? repository.distinctApps()) ?? [])
            .map { AppInfo(bundleId: $0.bundleId, name: $0.name) }
        reloadItems()
    }

    /// Number of items loaded at a time; further pages load as the list scrolls.
    static let pageSize = 50
    /// How close to the end of the loaded items (in cards) the next page is loaded.
    private static let loadMoreThreshold = 10
    /// Whether more items may exist beyond the ones loaded so far.
    private(set) var hasMoreItems = false
    /// How many items match the current board, search and filters in total,
    /// including pages not loaded yet; shown in the header.
    private(set) var totalCount = 0

    /// Re-queries only the displayed items, applying the current search text,
    /// selected board, and active filters. Loads the first page and resets the
    /// selection to the first item.
    private func reloadItems() {
        items = fetchItems(offset: 0)
        hasMoreItems = items.count == Self.pageSize
        totalCount = countItems()
        selectedIndex = 0
        revealVisibleLockedItems()
    }

    /// Loads the next page when the given card is near the end of the loaded items.
    /// Called as cards scroll into view and as the selection moves.
    /// - Parameter index: The index of the card that became visible or selected.
    func loadMoreIfNeeded(currentIndex index: Int) {
        guard hasMoreItems, index >= items.count - Self.loadMoreThreshold else { return }
        let page = fetchItems(offset: items.count)
        hasMoreItems = page.count == Self.pageSize
        // Skip items already shown, in case the history changed between pages.
        let shown = Set(items.map(\.id))
        items.append(contentsOf: page.filter { !shown.contains($0.id) })
        revealVisibleLockedItems()
    }

    /// The current search text and filter tokens, split by kind for the repository.
    private var listQuery: (text: String, kinds: Set<ClipKind>, appIds: Set<String>, boardIds: Set<String>) {
        var kinds: Set<ClipKind> = []
        var appIds: Set<String> = []
        var boardIds: Set<String> = []
        for token in filters {
            switch token {
            case .kind(let kind): kinds.insert(kind)
            case .app(let bundleId, _): appIds.insert(bundleId)
            case .board(let id, _, _): boardIds.insert(id)
            }
        }
        return (searchText.trimmingCharacters(in: .whitespaces), kinds, appIds, boardIds)
    }

    /// Counts all items matching the current search text, selected board and filters.
    /// - Returns: The total, or 0 if the read fails.
    private func countItems() -> Int {
        let (query, kinds, appIds, boardIds) = listQuery
        if query.isEmpty {
            return (try? repository.countRecent(boardId: selectedBoardId, kinds: kinds,
                                                appIds: appIds, boardIds: boardIds)) ?? 0
        }
        return (try? repository.countSearch(query, boardId: selectedBoardId, kinds: kinds,
                                            appIds: appIds, boardIds: boardIds)) ?? 0
    }

    /// Fetches one page of items for the current search text, selected board and filters.
    /// - Parameter offset: How many items of the ordered list to skip.
    /// - Returns: Up to `pageSize` items; empty if the read fails.
    private func fetchItems(offset: Int) -> [ClipItem] {
        let (query, kinds, appIds, boardIds) = listQuery
        if query.isEmpty {
            return (try? repository.fetchRecent(limit: Self.pageSize, offset: offset,
                                                boardId: selectedBoardId, kinds: kinds,
                                                appIds: appIds, boardIds: boardIds)) ?? []
        }
        return (try? repository.search(query, limit: Self.pageSize, offset: offset,
                                       boardId: selectedBoardId, kinds: kinds,
                                       appIds: appIds, boardIds: boardIds)) ?? []
    }

    // MARK: Boards

    /// Creates a new board and reloads. No-op if the trimmed name is empty.
    /// - Parameters:
    ///   - name: The board's display name.
    ///   - colorHex: The board's color as a hex string.
    ///   - isSecure: Whether items dropped on the board are locked automatically.
    func createBoard(name: String, colorHex: String, isSecure: Bool) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        _ = try? repository.createBoard(name: name, colorHex: colorHex, isSecure: isSecure)
        reload()
    }

    /// Updates the given board's name, color and secure flag, then reloads.
    /// Making a board secure locks the items already on it. No-op if the trimmed
    /// name is empty.
    /// - Parameters:
    ///   - board: The board to update.
    ///   - name: The new display name.
    ///   - colorHex: The new color as a hex string.
    ///   - isSecure: Whether items dropped on the board are locked automatically.
    func updateBoard(_ board: Board, name: String, colorHex: String, isSecure: Bool) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        try? repository.updateBoard(id: board.id, name: name, colorHex: colorHex, isSecure: isSecure)
        if isSecure && !board.isSecure {
            logFailure("lock board items",
                       userMessage: "Some items on this board could not be locked and are still unlocked. Items you locked before are safe.") {
                try repository.lockAll(inBoard: board.id, vault: vault)
            }
        }
        reload()
    }

    /// Deletes the given board and reloads; clears the selection if the deleted
    /// board was currently selected.
    /// - Parameter board: The board to delete.
    func deleteBoard(_ board: Board) {
        try? repository.deleteBoard(id: board.id)
        if selectedBoardId == board.id { selectedBoardId = nil }
        reload()
    }

    /// Moves a board one or more places left (negative) or right (positive),
    /// clamped to the ends, and persists the new order.
    /// - Parameters:
    ///   - boardId: The identifier of the board being moved.
    ///   - offset: The signed number of places to move.
    func moveBoard(_ boardId: String, by offset: Int) {
        guard let from = boards.firstIndex(where: { $0.id == boardId }) else { return }
        let to = min(max(from + offset, 0), boards.count - 1)
        guard to != from else { return }
        var reordered = boards
        reordered.insert(reordered.remove(at: from), at: to)
        applyBoardOrder(reordered)
    }

    /// Whether the board can move by the given offset without leaving the strip.
    /// - Parameters:
    ///   - boardId: The identifier of the board.
    ///   - offset: The signed number of places to move.
    /// - Returns: `true` if the move would change the board's position.
    func canMoveBoard(_ boardId: String, by offset: Int) -> Bool {
        guard let from = boards.firstIndex(where: { $0.id == boardId }) else { return false }
        return boards.indices.contains(from + offset)
    }

    /// Shows a new board order and stores it; does nothing if it is unchanged.
    /// - Parameter reordered: The boards in their new display order.
    private func applyBoardOrder(_ reordered: [Board]) {
        guard reordered.map(\.id) != boards.map(\.id) else { return }
        boards = reordered
        logFailure("reorder boards") { try repository.reorderBoards(ids: reordered.map(\.id)) }
    }

    /// Used by drag and drop to assign the item to a board.
    /// Assigns an item to a board (or removes it from any board when nil).
    /// Items dropped on a secure board are locked.
    /// - Parameters:
    ///   - itemId: The identifier of the item to assign.
    ///   - boardId: The target board's identifier, or nil to unassign.
    func assign(itemId: String, toBoard boardId: String?) {
        try? repository.assign(itemId: itemId, toBoard: boardId)
        if let boardId, boards.first(where: { $0.id == boardId })?.isSecure == true {
            logFailure("lock item", userMessage: "This item could not be locked and is still unlocked. Items you locked before are safe.") {
                try repository.lock(itemId: itemId, vault: vault)
            }
        }
        reload()
    }

    /// Cycles the selected pinboard forward, wrapping from the last board back to
    /// "Clipboard History" (represented by a nil selection).
    func selectNextBoard() {
        moveBoardSelection(by: 1)
    }

    /// Cycles the selected pinboard backward, wrapping from "Clipboard History"
    /// to the last board.
    func selectPreviousBoard() {
        moveBoardSelection(by: -1)
    }

    /// Moves the pinboard selection by the given step across the ordered list
    /// `[nil, boards...]`, wrapping around at both ends.
    /// - Parameter step: The number of positions to move (typically +1 or -1).
    private func moveBoardSelection(by step: Int) {
        let ids: [String?] = [nil] + boards.map { $0.id }
        guard ids.count > 1 else { return }
        let current = ids.firstIndex(where: { $0 == selectedBoardId }) ?? 0
        let next = ((current + step) % ids.count + ids.count) % ids.count
        selectedBoardId = ids[next]
    }

    /// Starts the panel with a clean state on every open (search and filters are reset).
    func resetForShow() {
        needsAccessibility = AccessibilityGuide.isNeeded
        if !filters.isEmpty { filters = [] }
        if !searchText.isEmpty { searchText = "" }
        // A full reload: boards and filter options may have changed while hidden.
        reload()
        focusRequestID += 1
    }

    /// Toggles the pinned state of the given item and reloads, keeping the
    /// selection on the same item after the list is reordered.
    /// - Parameter item: The item whose pinned state is toggled.
    func togglePin(_ item: ClipItem) {
        try? repository.setPinned(itemId: item.id, isPinned: !item.isPinned)
        reload()
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            selectedIndex = index
        }
    }

    /// Opens the rename popover for the given item.
    /// - Parameter item: The item to rename.
    func beginRename(_ item: ClipItem) {
        renamingItem = item
    }

    /// Opens the rename popover for the currently selected item, if valid.
    func beginRenameSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        beginRename(items[selectedIndex])
    }

    /// Saves the title of the item being renamed, closes the popover, and reloads
    /// while keeping the selection on the same item.
    /// - Parameter title: The new title; blank removes the title.
    func commitRename(_ title: String) {
        guard let item = renamingItem else { return }
        try? repository.setTitle(itemId: item.id, title: title)
        renamingItem = nil
        reloadItems()
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            selectedIndex = index
        }
    }

    /// Toggles the pinned state of the currently selected item, if valid.
    func togglePinSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        togglePin(items[selectedIndex])
    }

    /// Deletes the given item from the store and the displayed list, adjusting
    /// the selection to remain valid.
    /// - Parameter item: The item to delete.
    func delete(_ item: ClipItem) {
        closeEditorIfEditing(item)
        try? repository.delete(item)
        if items.contains(where: { $0.id == item.id }) { totalCount = max(totalCount - 1, 0) }
        items.removeAll { $0.id == item.id }
        selectedIndex = min(selectedIndex, max(items.count - 1, 0))
    }

    /// Clears the clipboard history: removes every item that is neither pinned nor
    /// assigned to a board (and its blob files), then reloads the list.
    func clearHistory() {
        try? repository.deleteAll(includingKept: false)
        reload()
        selectedIndex = 0
    }

    // MARK: Editing

    /// Opens the editor for text-based items.
    ///
    /// A locked item is edited from its decrypted copy: Touch ID is asked first
    /// unless the session is already unlocked, and the editor opens once the item
    /// is revealed. Its content stays in memory only.
    /// - Parameter item: The item to edit.
    func beginEdit(_ item: ClipItem) {
        // The editor shows the full text, which the privacy view must keep hidden.
        guard !isPrivacyMode else { return }
        guard item.kind == .text || item.kind == .rich || item.kind == .url else { return }
        guard item.isLocked else {
            editingRichData = nil
            editingText = item.textContent ?? ""
            editingItem = item
            return
        }
        if let clip = revealed[item.id] { return openLockedEditor(clip) }
        Task {
            guard await authenticate(reason: "edit a locked item"),
                  let clip = revealed[item.id], !isPrivacyMode else { return }
            openLockedEditor(clip)
        }
    }

    /// Opens the editor on a revealed locked item's decrypted text and formatting.
    /// - Parameter clip: The revealed item.
    private func openLockedEditor(_ clip: RevealedClip) {
        editingRichData = clip.item.kind == .rich ? clip.blobData : nil
        editingText = clip.item.textContent ?? ""
        editingItem = clip.item
    }

    /// Opens the editor for the currently selected item, if valid.
    func beginEditSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        beginEdit(items[selectedIndex])
    }

    /// When rtfData is provided, the item is saved as formatted (rich) text.
    /// Persists the edited text for the item being edited, then closes the
    /// editor and reloads.
    /// - Parameter rtfData: Optional RTF data; when provided the item is saved
    ///   as rich text.
    func saveEdit(rtfData: Data? = nil) {
        if let editingItem {
            if editingItem.isLocked {
                logFailure("edit locked item", userMessage: "The locked item could not be saved. It still has its previous content.") {
                    try repository.updateLockedText(itemId: editingItem.id, newText: editingText,
                                                    rtfData: rtfData, vault: vault)
                }
                // Show the new content: drop the stale decrypted copy and reveal again.
                revealed[editingItem.id] = nil
            } else {
                try? repository.updateText(itemId: editingItem.id,
                                           newText: editingText,
                                           rtfData: rtfData)
            }
        }
        closeEditor()
        reload()
        revealVisibleLockedItems()
    }

    /// Closes the editor and forgets the text and formatting it was showing.
    private func closeEditor() {
        // Close the window here too: the panel's view that normally reacts to
        // `editingItem` may be hidden, and the window must not outlive the content.
        EditorWindowController.shared.dismiss()
        editingItem = nil
        editingText = ""
        editingRichData = nil
    }

    /// Closes the editor without saving any changes.
    func cancelEdit() {
        closeEditor()
    }

    /// Closes the editor of a locked item without saving, and tells the user why.
    /// - Parameter reason: The message shown in the panel.
    func closeLockedEditor(reason: String) {
        guard editingItem?.isLocked == true else { return }
        closeEditor()
        showError(reason)
    }

    /// Closes the editor if it shows the given item, whose lock state or existence
    /// is about to change; the editor's copy would otherwise be stale or, after
    /// locking, plaintext of a locked item.
    /// - Parameter item: The item being locked, unlocked or deleted.
    private func closeEditorIfEditing(_ item: ClipItem) {
        if editingItem?.id == item.id { closeEditor() }
    }

    /// Deletes the currently selected item, if valid.
    func deleteSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        delete(items[selectedIndex])
    }

    /// Moves the selection by the given offset, clamped to the item bounds.
    /// - Parameter delta: The signed number of positions to move.
    func moveSelection(by delta: Int) {
        guard !items.isEmpty else { return }
        selectedIndex = min(max(selectedIndex + delta, 0), items.count - 1)
        loadMoreIfNeeded(currentIndex: selectedIndex)
    }

    /// Triggers the paste callback for the currently selected item, if valid.
    /// A hidden locked item is revealed with Touch ID instead of being pasted.
    func pasteSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        let item = items[selectedIndex]
        withRevealed(item, reason: "show a locked item") { [weak self] revealed in
            self?.onPaste?(item, revealed)
        }
    }

    /// Copies the currently selected item to the pasteboard without pasting it.
    /// A hidden locked item is revealed with Touch ID instead of being copied.
    func copySelected() {
        guard items.indices.contains(selectedIndex) else { return }
        let item = items[selectedIndex]
        withRevealed(item, reason: "show a locked item") { [weak self] revealed in
            self?.onCopy?(item, revealed)
        }
    }

    // MARK: Locking

    /// Unlocks the security session with Touch ID and reveals the locked items in view.
    func unlockSession() {
        Task { await authenticate(reason: "show your locked items") }
    }

    /// Locks the security session immediately, hiding all revealed items.
    func lockSession() {
        session.lock()
    }

    /// Locks an unlocked item, or removes the lock from a locked one (which needs
    /// Touch ID), then reloads.
    /// - Parameter item: The item whose lock state is toggled.
    func toggleLock(_ item: ClipItem) {
        closeEditorIfEditing(item)
        if !item.isLocked {
            logFailure("lock item", userMessage: "This item could not be locked and is still unlocked. Items you locked before are safe.") {
                try repository.lock(itemId: item.id, vault: vault)
            }
            reload()
            return
        }
        Task {
            guard await authenticate(reason: "remove the lock from an item"),
                  let context = session.context else { return }
            logFailure("remove lock", userMessage: "The lock could not be removed. The item is still locked.") {
                try repository.removeLock(itemId: item.id, vault: vault, context: context)
            }
            reload()
        }
    }

    /// Toggles the lock of the currently selected item, if valid.
    func toggleLockSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        toggleLock(items[selectedIndex])
    }

    /// Runs `action` with the item's decrypted content: immediately for unlocked
    /// items (with `nil`) and for locked items that are already revealed.
    ///
    /// A hidden locked item is only revealed (after Touch ID), and `action` does
    /// not run: the user first sees what they are about to paste, and pastes it
    /// with a second click or Return. Pasting right after the prompt would send
    /// content the user has not seen into whatever app is in front.
    /// - Parameters:
    ///   - item: The item about to be used.
    ///   - reason: Completes the prompt's sentence "Copia is trying to …".
    ///   - action: Receives the decrypted content, or `nil` for unlocked items.
    private func withRevealed(_ item: ClipItem, reason: String,
                              action: @escaping (RevealedClip?) -> Void) {
        guard item.isLocked else { return action(nil) }
        if let cached = revealed[item.id] { return action(cached) }
        Task { await authenticate(reason: reason) }
    }

    /// Prompts for Touch ID if needed, then reveals the locked items in view and
    /// hands keyboard focus back to the panel.
    /// - Parameter reason: Completes the prompt's sentence "Copia is trying to …".
    /// - Returns: `true` if the session is unlocked.
    @discardableResult
    private func authenticate(reason: String) async -> Bool {
        let wasUnlocked = session.isUnlocked
        let ok = await session.unlock(reason: reason)
        if !wasUnlocked { onRefocus?() }
        if ok { revealVisibleLockedItems() }
        return ok
    }

    /// Decrypts the locked items in the current list that are not revealed yet.
    /// Does nothing while the session is locked.
    private func revealVisibleLockedItems() {
        guard session.isUnlocked, let context = session.context else { return }
        var failures = 0
        for item in items where item.isLocked && revealed[item.id] == nil {
            do {
                let clip = try repository.reveal(item, vault: vault, context: context)
                revealed[item.id] = clip
                if clip.blobMissing {
                    failures += 1
                    NSLog("Copia: a locked item's sealed file is missing or unreadable")
                }
            } catch {
                failures += 1
                NSLog("Copia: failed to reveal locked item: \(error)")
            }
        }
        if failures > 0 {
            showError(failures == 1
                ? "A locked item could not be fully opened. Its encrypted data may be missing or damaged."
                : "\(failures) locked items could not be fully opened. Their encrypted data may be missing or damaged.")
        }
    }

    /// Shows a short error at the top of the panel and clears it after a few seconds.
    /// - Parameter message: The text to show; it must not contain clipboard content.
    func showError(_ message: String) {
        errorMessage = message
        errorClearTask?.cancel()
        errorClearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            guard !Task.isCancelled else { return }
            self?.errorMessage = nil
        }
    }

    /// Runs a throwing operation and logs its error instead of propagating it.
    /// - Parameters:
    ///   - action: A short description used in the log message.
    ///   - userMessage: Shown at the top of the panel if the operation fails, for
    ///     failures the user must know about; `nil` to only log.
    ///   - body: The operation to run.
    private func logFailure(_ action: String, userMessage: String? = nil, _ body: () throws -> Void) {
        do {
            try body()
        } catch {
            NSLog("Copia: failed to \(action): \(error)")
            if let userMessage { showError(userMessage) }
        }
    }
}
