import SwiftUI
import UniformTypeIdentifiers

/// The panel's SwiftUI content: a search bar + a horizontally scrolling card row.
/// Keyboard events are captured on the NSPanel side and forwarded to the view model.
struct PanelView: View {
    /// The view model driving the panel's items, search, filters, and boards.
    @Bindable var model: PanelViewModel
    /// Whether the search text field currently holds keyboard focus.
    @FocusState private var searchFocused: Bool

    /// The panel's layout: header strip (search, board chips, overflow menu)
    /// above the horizontally scrolling card row.
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                // The window can be dragged by grabbing the header strip's empty area.
                WindowDragArea()
                HStack(spacing: 12) {
                    searchBar
                    boardChips
                    Spacer(minLength: 0)
                    itemCount
                    lockButton
                    moreMenu
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 48)   // Fixed; all remaining space goes to the cards.
            cards
                .overlay(alignment: .top) {
                    if let message = model.errorMessage {
                        errorBanner(message)
                    } else if model.needsAccessibility {
                        accessibilityBanner
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .accessibilityPermissionGranted)) { _ in
                    model.needsAccessibility = false
                }
                .animation(.easeOut(duration: 0.2), value: model.errorMessage)
        }
        .frame(minWidth: PanelController.minimumSize.width, maxWidth: .infinity,
               minHeight: PanelController.minimumSize.height, maxHeight: .infinity)
        .background(.ultraThinMaterial)
        .onChange(of: model.editingItem?.id) { _, newId in
            if newId != nil {
                EditorWindowController.shared.present(model: model)
            } else {
                EditorWindowController.shared.dismiss()
            }
        }
    }

    /// Whether the filter popover is currently presented.
    @State private var showFilterPopover = false
    /// Whether the "Clear History" confirmation dialog is shown.
    @State private var showClearConfirm = false
    /// Whether the search bar has been manually expanded to its wide form.
    @State private var searchExpanded = false

    /// Is search in use? (stays open while there is text, a token, or focus)
    private var searchActive: Bool {
        searchExpanded || !model.searchText.isEmpty || !model.filters.isEmpty
    }

    /// Paste.app style: just a magnifying glass when collapsed; expands into a
    /// search bar on click (or while typing). Filter tokens sit as chips to the left of the text.
    /// The search field with leading filter chips and a trailing filter button.
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            if searchActive {
                ForEach(model.filters) { token in
                    FilterChip(token: token) {
                        model.toggleFilter(token)
                    }
                }
            }

            // The field stays focused even while collapsed (zero width): once
            // typing starts, onChange expands the bar automatically.
            TextField("Search", text: $model.searchText)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .frame(maxWidth: searchActive ? .infinity : 0)
                .clipped()

            if searchActive {
                Button {
                    showFilterPopover = true
                } label: {
                    Image(systemName: "line.3.horizontal.decrease")
                        .foregroundStyle(model.filters.isEmpty ? .secondary : .primary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showFilterPopover, arrowEdge: .bottom) {
                    FilterPopover(model: model)
                }
            }
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.quaternary.opacity(0.5),
                    in: RoundedRectangle(cornerRadius: searchActive ? 8 : 15))
        .contentShape(Rectangle())
        .onTapGesture {
            searchExpanded = true
            searchFocused = true
        }
        .frame(maxWidth: searchActive ? 460 : nil)
        .animation(.easeOut(duration: 0.15), value: searchActive)
        .onAppear { searchFocused = true }
        .onChange(of: model.focusRequestID) { _, _ in
            // The panel was reopened: start collapsed if the search was cleared.
            searchExpanded = false
            searchFocused = true
        }
        .onChange(of: model.searchText) { _, newValue in
            if !newValue.isEmpty { searchExpanded = true }
        }
    }

    // MARK: Board chips

    /// Whether the "new board" creation popover is currently presented.
    @State private var showNewBoardPopover = false

    /// The board whose edit popover is currently presented, or nil when none is open.
    @State private var editingBoard: Board?

    /// The natural width of the board chips laid out in one row, or `.infinity`
    /// until the chips have been measured.
    private var boardStripContentWidth: CGFloat {
        let widths = model.boards.compactMap { boardChipWidths[$0.id] }
        guard !widths.isEmpty, widths.count == model.boards.count else { return .infinity }
        return widths.reduce(0, +) + Self.boardChipSpacing * CGFloat(widths.count - 1)
    }

    /// The row of board (category) chips, including the built-in Clipboard
    /// History chip and a button to create a new board.
    private var boardChips: some View {
        HStack(spacing: 8) {
            BoardChip(
                title: "Clipboard History",
                color: nil,
                icon: "clock.arrow.circlepath",
                isSelected: model.selectedBoardId == nil,
                onSelect: { model.selectedBoardId = nil },
                onDropItem: { id in model.assign(itemId: id, toBoard: nil) }
            )
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Self.boardChipSpacing) {
                    ForEach(model.boards) { board in
                        boardChip(for: board)
                    }
                }
                .onPreferenceChange(BoardChipWidthKey.self) { boardChipWidths = $0 }
            }
            // As wide as its chips while they fit; once the header runs out of room
            // the strip shrinks to the space left and scrolls.
            .frame(maxWidth: boardStripContentWidth)

            Button {
                showNewBoardPopover = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showNewBoardPopover, arrowEdge: .bottom) {
                BoardFormPopover { name, colorHex, isSecure in
                    model.createBoard(name: name, colorHex: colorHex, isSecure: isSecure)
                    showNewBoardPopover = false
                }
            }
            .onChange(of: showNewBoardPopover) { _, isOpen in
                // The panel's keyboard shortcuts are disabled while the popover is open.
                model.isModalOpen = isOpen
            }
            .onChange(of: editingBoard) { _, board in
                // The panel's keyboard shortcuts are disabled while the edit popover is open.
                model.isModalOpen = (board != nil)
            }
        }
    }

    // MARK: Board reordering

    /// A board chip drag in progress.
    private struct BoardDrag {
        /// The dragged board's identifier.
        let id: String
        /// The chip's leading edge in the strip when the drag started.
        let startMinX: CGFloat
        /// How far the pointer has moved horizontally since the drag started.
        var translation: CGFloat
    }

    /// Collects each board chip's width, keyed by board id.
    private struct BoardChipWidthKey: PreferenceKey {
        /// No widths until the chips are laid out.
        static let defaultValue: [String: CGFloat] = [:]
        /// Merges the widths reported by individual chips.
        /// - Parameters:
        ///   - value: The widths collected so far.
        ///   - nextValue: Returns the next chip's width.
        static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
            value.merge(nextValue()) { $1 }
        }
    }

    /// Spacing between board chips; also used to compute chip positions while dragging.
    private static let boardChipSpacing: CGFloat = 8

    /// The board chip drag in progress, or nil when no chip is being dragged.
    @State private var boardDrag: BoardDrag?
    /// The measured width of each board chip, keyed by board id.
    @State private var boardChipWidths: [String: CGFloat] = [:]

    /// The leading edge of a board's chip in the strip, computed from the current
    /// board order and the measured chip widths.
    /// - Parameter id: The board's identifier.
    /// - Returns: The chip's leading x position relative to the first chip.
    private func boardChipMinX(of id: String) -> CGFloat {
        var x: CGFloat = 0
        for board in model.boards {
            if board.id == id { break }
            x += (boardChipWidths[board.id] ?? 0) + Self.boardChipSpacing
        }
        return x
    }

    /// The horizontal offset that keeps the dragged chip under the pointer even
    /// as its slot in the strip changes.
    /// - Parameter id: The board's identifier.
    /// - Returns: The offset for the dragged chip, or zero for every other chip.
    private func boardDragOffset(for id: String) -> CGFloat {
        guard let drag = boardDrag, drag.id == id else { return 0 }
        return drag.startMinX + drag.translation - boardChipMinX(of: id)
    }

    /// Follows a board chip drag: the chip tracks the pointer, and each time one
    /// of its edges passes the middle of a neighbour the two swap places.
    /// - Parameters:
    ///   - id: The dragged board's identifier.
    ///   - translation: The pointer's horizontal movement since the drag started.
    private func boardDragChanged(_ id: String, translation: CGFloat) {
        if boardDrag?.id != id {
            boardDrag = BoardDrag(id: id, startMinX: boardChipMinX(of: id), translation: 0)
            NSCursor.closedHand.push()
        }
        boardDrag?.translation = translation
        guard let drag = boardDrag, let width = boardChipWidths[id] else { return }
        let minX = drag.startMinX + translation
        let maxX = minX + width

        // One neighbour at a time; a fast drag may pass several in one update.
        for _ in model.boards {
            guard let index = model.boards.firstIndex(where: { $0.id == id }) else { return }
            if index + 1 < model.boards.count, maxX > boardChipMidX(at: index + 1) {
                swapDraggedBoard(id, by: 1)
            } else if index > 0, minX < boardChipMidX(at: index - 1) {
                swapDraggedBoard(id, by: -1)
            } else {
                break
            }
        }
    }

    /// The horizontal middle of the chip at the given position in the strip.
    /// - Parameter index: An index into `model.boards`.
    /// - Returns: The chip's middle x position relative to the first chip.
    private func boardChipMidX(at index: Int) -> CGFloat {
        let board = model.boards[index]
        return boardChipMinX(of: board.id) + (boardChipWidths[board.id] ?? 0) / 2
    }

    /// Moves the dragged board one place, animating the neighbour into the freed
    /// slot, with a light haptic tap.
    /// - Parameters:
    ///   - id: The dragged board's identifier.
    ///   - step: -1 to move left, 1 to move right.
    private func swapDraggedBoard(_ id: String, by step: Int) {
        withAnimation(.snappy(duration: 0.22)) { model.moveBoard(id, by: step) }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    /// Ends a board chip drag: the chip settles into its slot.
    private func boardDragEnded() {
        guard boardDrag != nil else { return }
        NSCursor.pop()
        withAnimation(.snappy(duration: 0.22)) { boardDrag = nil }
    }

    /// One board chip with its context menu and edit popover. The chip can be
    /// dragged sideways to reorder the strip (see "Board reordering").
    /// - Parameter board: The board the chip stands for.
    /// - Returns: The configured chip.
    private func boardChip(for board: Board) -> some View {
        let isDragged = boardDrag?.id == board.id
        return BoardChip(
            title: board.name,
            color: Color(hex: board.colorHex),
            icon: nil,
            isSelected: model.selectedBoardId == board.id,
            onSelect: { model.selectedBoardId = board.id },
            onDropItem: { id in model.assign(itemId: id, toBoard: board.id) },
            isSecure: board.isSecure
        )
        .background(GeometryReader { proxy in
            Color.clear.preference(key: BoardChipWidthKey.self, value: [board.id: proxy.size.width])
        })
        // The lifted look of the chip being dragged.
        .background(.regularMaterial.opacity(isDragged ? 1 : 0), in: Capsule())
        .scaleEffect(isDragged ? 1.06 : 1)
        .shadow(color: .black.opacity(isDragged ? 0.3 : 0), radius: 6, y: 2)
        .offset(x: boardDragOffset(for: board.id))
        .zIndex(isDragged ? 1 : 0)
        // The dragged chip follows the pointer directly: its slot changes and its
        // offset must apply together, without the neighbours' slide animation.
        .transaction { if isDragged { $0.animation = nil } }
        .gesture(
            // Global coordinates: the chip itself moves during the drag.
            DragGesture(minimumDistance: 5, coordinateSpace: .global)
                .onChanged { boardDragChanged(board.id, translation: $0.translation.width) }
                .onEnded { _ in boardDragEnded() }
        )
        .contextMenu {
            Button("Edit Board…") {
                editingBoard = board
            }
            Divider()
            Button("Move Left") {
                withAnimation(.snappy) { model.moveBoard(board.id, by: -1) }
            }
            .disabled(!model.canMoveBoard(board.id, by: -1))
            Button("Move Right") {
                withAnimation(.snappy) { model.moveBoard(board.id, by: 1) }
            }
            .disabled(!model.canMoveBoard(board.id, by: 1))
            Divider()
            Button("Delete Board", role: .destructive) {
                model.deleteBoard(board)
            }
        }
        .popover(isPresented: Binding(
            get: { editingBoard?.id == board.id },
            set: { if !$0 { editingBoard = nil } }
        ), arrowEdge: .bottom) {
            BoardFormPopover(title: "Edit Board", submitLabel: "Save",
                             initialName: board.name,
                             initialColor: board.colorHex,
                             initialSecure: board.isSecure) { name, colorHex, isSecure in
                model.updateBoard(board, name: name, colorHex: colorHex,
                                  isSecure: isSecure)
                editingBoard = nil
            }
        }
    }

    // MARK: Lock button

    /// The line shown on cards hidden by the privacy view, or `nil` when contents show.
    private var maskNote: String? {
        model.isPrivacyMode ? "Your screen is being shared" : nil
    }

    /// Shows whether locked items are revealed; clicking locks the session, or
    /// asks for Touch ID to reveal locked items.
    private var lockButton: some View {
        Button {
            if model.session.isUnlocked {
                model.lockSession()
            } else {
                model.unlockSession()
            }
        } label: {
            Image(systemName: model.session.isUnlocked ? "lock.open.fill" : "lock.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(model.session.isUnlocked ? "Lock now" : "Reveal locked items (Touch ID)")
    }

    // MARK: Top-right "..." menu

    /// Top-right overflow menu ("…") exposing app-level actions such as
    /// opening Settings, clearing history, and quitting the app.
    private var moreMenu: some View {
        Menu {
            Button("Settings…") {
                // Close the floating panel first so it does not cover the window.
                model.onClose?()
                SettingsWindow.show()
            }
            .keyboardShortcut(",", modifiers: .command)

            Divider()

            Button("Clear History…", role: .destructive) {
                showClearConfirm = true
            }

            Divider()

            Button("Quit Copia") {
                NSApp.terminate(nil)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .confirmationDialog("Clear clipboard history?", isPresented: $showClearConfirm,
                            titleVisibility: .visible) {
            Button("Clear History", role: .destructive) {
                model.clearHistory()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Pinned items and items on boards are kept. This cannot be undone.")
        }
        .onChange(of: showClearConfirm) { _, isOpen in
            // The panel's keyboard shortcuts are disabled while the dialog is open.
            model.isModalOpen = isOpen
        }
    }

    // MARK: Item count

    /// The number of items in the current view (board, search and filters),
    /// counting pages not loaded yet. Hidden when the list is empty.
    @ViewBuilder
    private var itemCount: some View {
        if model.totalCount > 0 {
            let isSearch = !model.searchText.trimmingCharacters(in: .whitespaces).isEmpty
                || !model.filters.isEmpty
            let noun = isSearch
                ? (model.totalCount == 1 ? "result" : "results")
                : (model.totalCount == 1 ? "item" : "items")
            Text("\(model.totalCount) \(noun)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .fixedSize()
        }
    }

    // MARK: Error banner

    /// The lasting banner shown while Copia cannot paste for lack of the
    /// Accessibility permission, with a button that opens System Settings.
    private var accessibilityBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.raised.fill")
            Text("Pasting is off: Copia needs Accessibility permission. Cards are only copied.")
                .lineLimit(2)
            Button("Allow…") {
                AccessibilityGuide.openSettings()
                AccessibilityGuide.showIfNeeded()
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(Color.white.opacity(0.9)))
            .foregroundStyle(Color.black)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.92), in: RoundedRectangle(cornerRadius: 10))
        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .padding(.top, 6)
    }

    /// A red bar at the top of the card area for failures the user must notice,
    /// such as an item that could not be locked. Click it to dismiss.
    /// - Parameter message: The text to show.
    /// - Returns: The banner view.
    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.red.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
        .padding(.top, 6)
        .transition(.move(edge: .top).combined(with: .opacity))
        .onTapGesture { model.errorMessage = nil }
    }

    // MARK: Window drag area

    /// A transparent AppKit view that moves the window when pressed and dragged.
    private struct WindowDragArea: NSViewRepresentable {
        /// Creates the underlying drag-handle AppKit view.
        /// - Parameter context: The representable context.
        /// - Returns: A new `DragHandleNSView`.
        func makeNSView(context: Context) -> DragHandleNSView { DragHandleNSView() }
        /// Updates the AppKit view. No state to synchronize.
        /// - Parameters:
        ///   - nsView: The managed drag-handle view.
        ///   - context: The representable context.
        func updateNSView(_ nsView: DragHandleNSView, context: Context) {}
    }

    /// An AppKit view that initiates a window drag when the user presses and
    /// drags on it.
    final class DragHandleNSView: NSView {
        /// Begins dragging the host window on mouse-down.
        /// - Parameter event: The originating mouse-down event.
        override func mouseDown(with event: NSEvent) {
            // PanelController watches the move, keeps the panel on screen and saves it.
            window?.performDrag(with: event)
        }
    }

    /// The horizontally scrolling row of clip cards, or a placeholder message
    /// when there are no items to show.
    @ViewBuilder
    private var cards: some View {
        if model.items.isEmpty {
            Text(model.searchText.isEmpty ? "Nothing copied yet" : "No results")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                            ClipCardView(item: item, isSelected: index == model.selectedIndex,
                                         revealed: model.revealed[item.id],
                                         maskNote: maskNote)
                                .id(item.id)
                                .onAppear { model.loadMoreIfNeeded(currentIndex: index) }
                                .onTapGesture {
                                    model.selectedIndex = index
                                    model.pasteSelected()
                                }
                                .popover(isPresented: Binding(
                                    get: { model.renamingItem?.id == item.id },
                                    set: { if !$0 { model.renamingItem = nil } }
                                ), arrowEdge: .top) {
                                    CardTitlePopover(initialTitle: item.title ?? "") { title in
                                        model.commitRename(title)
                                    }
                                }
                                .contextMenu {
                                    Button("Rename…") {
                                        model.beginRename(item)
                                    }
                                    .keyboardShortcut("r")
                                    Button(item.isPinned ? "Unpin" : "Pin") {
                                        model.togglePin(item)
                                    }
                                    .keyboardShortcut("p")
                                    Button(item.isLocked ? "Remove Lock" : "Lock") {
                                        model.toggleLock(item)
                                    }
                                    .keyboardShortcut("l")
                                    if item.kind == .text || item.kind == .rich || item.kind == .url {
                                        Button("Edit") {
                                            model.beginEdit(item)
                                        }
                                        .keyboardShortcut("e")
                                    }
                                    Button("Delete", role: .destructive) {
                                        model.delete(item)
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onChange(of: model.renamingItem?.id) { _, id in
                    // The panel's keyboard shortcuts are disabled while the rename popover is open.
                    model.isModalOpen = (id != nil)
                }
                .onChange(of: model.selectedIndex) { _, newIndex in
                    guard model.items.indices.contains(newIndex) else { return }
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(model.items[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }
}
