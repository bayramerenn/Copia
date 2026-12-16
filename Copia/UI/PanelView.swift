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
                    lockButton
                    moreMenu
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 48)   // Fixed; all remaining space goes to the cards.
            cards
        }
        .frame(minWidth: 420, maxWidth: .infinity, minHeight: 340, maxHeight: .infinity)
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
                HStack(spacing: 8) {
                    ForEach(model.boards) { board in
                        BoardChip(
                            title: board.name,
                            color: Color(hex: board.colorHex),
                            icon: nil,
                            isSelected: model.selectedBoardId == board.id,
                            onSelect: { model.selectedBoardId = board.id },
                            onDropItem: { id in model.assign(itemId: id, toBoard: board.id) },
                            isSecure: board.isSecure,
                            boardID: board.id,
                            onMoveBoard: { dragged in model.moveBoard(dragged, onto: board.id) }
                        )
                        .contextMenu {
                            Button("Edit Board…") {
                                editingBoard = board
                            }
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
                }
            }
            .frame(maxWidth: 400)
            .fixedSize(horizontal: true, vertical: false)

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

    // MARK: Lock button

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

            Button("Clear History", role: .destructive) {
                model.clearHistory()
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
                                         revealed: model.revealed[item.id])
                                .id(item.id)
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
                                    if !item.isLocked,
                                       item.kind == .text || item.kind == .rich || item.kind == .url {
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
