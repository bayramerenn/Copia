import Foundation
import Observation

/// The panel's state: the displayed items and the keyboard selection.
@MainActor
@Observable
final class PanelViewModel {
    /// The data source used to fetch, search, and mutate clips and boards.
    private let repository: ClipRepository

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

    /// The item being edited; the editor is open while this is non-nil.
    var editingItem: ClipItem?
    /// The working text buffer bound to the editor while editing an item.
    var editingText: String = ""

    /// True while a layer such as a popover/sheet is open; the panel's custom
    /// keyboard capture (arrows, Return, ⌘⌫...) is disabled so keys reach the form.
    var isModalOpen = false

    /// Called when Return is pressed or a card is clicked.
    var onPaste: ((ClipItem) -> Void)?
    /// Called to copy the selected item to the pasteboard without pasting it.
    var onCopy: ((ClipItem) -> Void)?
    /// Called when Esc is pressed.
    var onClose: (() -> Void)?

    /// Creates the view model backed by the given repository.
    /// - Parameter repository: The store used for all clip and board operations.
    init(repository: ClipRepository) {
        self.repository = repository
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

    /// Re-queries only the displayed items, applying the current search text,
    /// selected board, and active filters. Resets the selection to the first item.
    private func reloadItems() {
        let query = searchText.trimmingCharacters(in: .whitespaces)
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

        if query.isEmpty {
            items = (try? repository.fetchRecent(limit: 50, boardId: selectedBoardId,
                                                 kinds: kinds, appIds: appIds,
                                                 boardIds: boardIds)) ?? []
        } else {
            items = (try? repository.search(query, limit: 50, boardId: selectedBoardId,
                                            kinds: kinds, appIds: appIds,
                                            boardIds: boardIds)) ?? []
        }
        selectedIndex = 0
    }

    // MARK: Boards

    /// Creates a new board and reloads. No-op if the trimmed name is empty.
    /// - Parameters:
    ///   - name: The board's display name.
    ///   - colorHex: The board's color as a hex string.
    func createBoard(name: String, colorHex: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        _ = try? repository.createBoard(name: name, colorHex: colorHex)
        reload()
    }

    /// Updates the given board's name and color, then reloads.
    /// No-op if the trimmed name is empty.
    /// - Parameters:
    ///   - board: The board to update.
    ///   - name: The new display name.
    ///   - colorHex: The new color as a hex string.
    func updateBoard(_ board: Board, name: String, colorHex: String) {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        try? repository.updateBoard(id: board.id, name: name, colorHex: colorHex)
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

    /// Used by drag and drop to assign the item to a board.
    /// Assigns an item to a board (or removes it from any board when nil).
    /// - Parameters:
    ///   - itemId: The identifier of the item to assign.
    ///   - boardId: The target board's identifier, or nil to unassign.
    func assign(itemId: String, toBoard boardId: String?) {
        try? repository.assign(itemId: itemId, toBoard: boardId)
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

    /// Toggles the pinned state of the currently selected item, if valid.
    func togglePinSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        togglePin(items[selectedIndex])
    }

    /// Deletes the given item from the store and the displayed list, adjusting
    /// the selection to remain valid.
    /// - Parameter item: The item to delete.
    func delete(_ item: ClipItem) {
        try? repository.delete(item)
        items.removeAll { $0.id == item.id }
        selectedIndex = min(selectedIndex, max(items.count - 1, 0))
    }

    /// Clears the entire clipboard history, removing all captured items
    /// (and their blob files) while keeping the user's boards intact.
    func clearHistory() {
        try? repository.deleteAll()
        items.removeAll()
        selectedIndex = 0
    }

    // MARK: Editing

    /// Opens the editor for text-based items.
    func beginEdit(_ item: ClipItem) {
        guard item.kind == .text || item.kind == .rich || item.kind == .url else { return }
        editingText = item.textContent ?? ""
        editingItem = item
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
            try? repository.updateText(itemId: editingItem.id,
                                       newText: editingText,
                                       rtfData: rtfData)
        }
        editingItem = nil
        reload()
    }

    /// Closes the editor without saving any changes.
    func cancelEdit() {
        editingItem = nil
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
    }

    /// Triggers the paste callback for the currently selected item, if valid.
    func pasteSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        onPaste?(items[selectedIndex])
    }

    /// Copies the currently selected item to the pasteboard without pasting it.
    func copySelected() {
        guard items.indices.contains(selectedIndex) else { return }
        onCopy?(items[selectedIndex])
    }
}
