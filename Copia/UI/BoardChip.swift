import SwiftUI
import UniformTypeIdentifiers

/// Carries the identity of the card drag in progress within the panel; because
/// the pasteboard type is dynamic and not recognized, the identity is shared here.
@MainActor
enum DragSession {
    /// Identifier of the clip item currently being dragged within the panel, or nil when no drag is active.
    static var draggedItemID: String?
    /// Identifier of the board chip currently being dragged to reorder boards, or nil when none is.
    static var draggedBoardID: String?
}

/// A single category tab in the header strip. Clicking it filters; dropping
/// a card onto it assigns the item to that category. Board chips can also be
/// dragged onto each other to reorder the strip.
struct BoardChip: View {
    /// The label shown on the chip.
    let title: String
    /// Optional accent color shown as a leading dot; used for board categories.
    let color: Color?
    /// Optional SF Symbol name shown when no color is provided.
    let icon: String?
    /// Whether this chip is the currently active filter.
    let isSelected: Bool
    /// Called when the chip is tapped to activate its filter.
    let onSelect: () -> Void
    /// Called with a dropped item's identifier when a card is dropped onto this chip.
    let onDropItem: (String) -> Void
    /// Whether the chip represents a secure board; shows a small lock after the title.
    var isSecure: Bool = false
    /// The board this chip stands for, or nil for the built-in "Clipboard History"
    /// chip. Only chips with a board id can be dragged to reorder.
    var boardID: String? = nil
    /// Called with the dragged board's identifier when another board chip is
    /// dragged over this one; the caller moves it to this chip's position.
    var onMoveBoard: ((String) -> Void)? = nil

    /// True while a card is hovering over the chip, used to highlight the drop target.
    @State private var isDropTarget = false

    /// Builds the capsule-shaped chip with optional color/icon, tap-to-filter, and drop handling.
    var body: some View {
        HStack(spacing: 5) {
            if let color {
                Circle()
                    .fill(color)
                    .frame(width: 9, height: 9)
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .lineLimit(1)
            if isSecure {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            Capsule().fill(
                isDropTarget ? Color.accentColor.opacity(0.35)
                    : isSelected ? Color.primary.opacity(0.14)
                    : Color.clear
            )
        )
        .contentShape(Capsule())
        .onTapGesture(perform: onSelect)
        .modifier(BoardDragSource(boardID: boardID))
        .onDrop(of: [UTType.item], delegate: BoardChipDropDelegate(
            boardID: boardID, isDropTarget: $isDropTarget,
            onDropItem: onDropItem, onMoveBoard: onMoveBoard))
    }
}

/// Makes a board chip draggable for reordering; does nothing for the built-in
/// "Clipboard History" chip.
private struct BoardDragSource: ViewModifier {
    /// The board the chip stands for, or nil when the chip is not draggable.
    let boardID: String?

    /// Adds a drag source that records the board id in `DragSession`.
    /// - Parameter content: The chip view.
    /// - Returns: The chip, draggable when it stands for a board.
    func body(content: Content) -> some View {
        if let boardID {
            content.onDrag {
                DragSession.draggedItemID = nil
                DragSession.draggedBoardID = boardID
                // A private type keeps the chip from being dropped into other apps as text.
                let provider = NSItemProvider()
                provider.registerDataRepresentation(forTypeIdentifier: UTType.data.identifier,
                                                    visibility: .ownProcess) { completion in
                    completion(Data(boardID.utf8), nil)
                    return nil
                }
                return provider
            }
        } else {
            content
        }
    }
}

/// Handles drops on a board chip: a dragged card is assigned to the board, a
/// dragged board chip is moved to this chip's position as soon as it hovers.
private struct BoardChipDropDelegate: DropDelegate {
    /// The board the target chip stands for, or nil for "Clipboard History".
    let boardID: String?
    /// Highlight flag of the target chip; set only while a card hovers.
    @Binding var isDropTarget: Bool
    /// Called with the dropped card's identifier.
    let onDropItem: (String) -> Void
    /// Called with the dragged board's identifier to move it here.
    let onMoveBoard: ((String) -> Void)?

    /// Accepts in-panel card drags anywhere and board drags only over other boards.
    /// - Parameter info: The drop information.
    /// - Returns: Whether the drop is accepted.
    func validateDrop(info: DropInfo) -> Bool {
        if DragSession.draggedItemID != nil { return true }
        return DragSession.draggedBoardID != nil && boardID != nil
    }

    /// Highlights the chip for a card, or reorders right away for a board chip.
    /// - Parameter info: The drop information.
    func dropEntered(info: DropInfo) {
        if DragSession.draggedItemID != nil {
            isDropTarget = true
        } else if let dragged = DragSession.draggedBoardID, boardID != nil, dragged != boardID {
            withAnimation(.easeInOut(duration: 0.15)) { onMoveBoard?(dragged) }
        }
    }

    /// Clears the card highlight when the drag leaves the chip.
    /// - Parameter info: The drop information.
    func dropExited(info: DropInfo) {
        isDropTarget = false
    }

    /// Shows a move cursor for board reordering and a copy cursor for cards.
    /// - Parameter info: The drop information.
    /// - Returns: The proposal for the current drag.
    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: DragSession.draggedBoardID != nil ? .move : .copy)
    }

    /// Finishes the drop: assigns a card, or ends a board drag (the order was
    /// already saved while hovering).
    /// - Parameter info: The drop information.
    /// - Returns: Whether the drop was handled.
    func performDrop(info: DropInfo) -> Bool {
        isDropTarget = false
        if let id = DragSession.draggedItemID {
            DragSession.draggedItemID = nil
            onDropItem(id)
            return true
        }
        if DragSession.draggedBoardID != nil {
            DragSession.draggedBoardID = nil
            return true
        }
        return false
    }
}

/// The board form shown when creating a board from the "+" button or editing
/// an existing one from its context menu: name + color selection.
struct BoardFormPopover: View {
    /// Title displayed above the form ("New Board" or "Edit Board").
    let title: String
    /// Label of the submit button ("Create" or "Save").
    let submitLabel: String
    /// Called with the entered name, selected color hex and secure flag on submit.
    let onSubmit: (String, String, Bool) -> Void

    /// The board name being typed by the user.
    @State private var name: String
    /// The currently selected color hex.
    @State private var selectedColor: String
    /// Whether items dropped on the board are locked automatically.
    @State private var isSecure: Bool

    /// Creates the form, optionally pre-filled with an existing board's values.
    /// - Parameters:
    ///   - title: Title displayed above the form.
    ///   - submitLabel: Label of the submit button.
    ///   - initialName: The name to pre-fill; empty when creating a new board.
    ///   - initialColor: The color hex to pre-select; defaults to the first palette entry.
    ///   - initialSecure: Whether the secure toggle starts on.
    ///   - onSubmit: Called with the entered name, selected color hex and secure flag on submit.
    init(title: String = "New Board", submitLabel: String = "Create",
         initialName: String = "", initialColor: String = Board.palette[0],
         initialSecure: Bool = false,
         onSubmit: @escaping (String, String, Bool) -> Void) {
        self.title = title
        self.submitLabel = submitLabel
        self.onSubmit = onSubmit
        _name = State(initialValue: initialName)
        _selectedColor = State(initialValue: initialColor)
        _isSecure = State(initialValue: initialSecure)
    }

    /// Builds the board form with a name field, color swatches, and a submit button.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
            TextField("Board name", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 200)
                .onSubmit(create)
            HStack(spacing: 8) {
                ForEach(Board.palette, id: \.self) { hex in
                    Circle()
                        .fill(Color(hex: hex))
                        .frame(width: 20, height: 20)
                        .overlay(
                            Circle().stroke(Color.primary.opacity(
                                selectedColor == hex ? 0.8 : 0), lineWidth: 2)
                        )
                        .onTapGesture { selectedColor = hex }
                }
            }
            Toggle("Lock items on this board", isOn: $isSecure)
                .help("Items dropped on a secure board are encrypted and need Touch ID to reveal or paste.")
            Button(submitLabel, action: create)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
    }

    /// Validates the trimmed name and forwards it with the selected color to `onSubmit`.
    private func create() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        onSubmit(name, selectedColor, isSecure)
    }
}

/// The popover for giving a card a title (e.g. "Client A – DB host").
/// Submitting a blank title removes it.
struct CardTitlePopover: View {
    /// Called with the entered title on submit.
    let onSubmit: (String) -> Void

    /// The title being typed by the user.
    @State private var title: String

    /// Creates the popover, pre-filled with the card's current title.
    /// - Parameters:
    ///   - initialTitle: The current title, or an empty string when untitled.
    ///   - onSubmit: Called with the entered title on submit.
    init(initialTitle: String, onSubmit: @escaping (String) -> Void) {
        self.onSubmit = onSubmit
        _title = State(initialValue: initialTitle)
    }

    /// Builds the form with a title field and a save button.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Card Title")
                .font(.headline)
            TextField("e.g. Client A – DB host", text: $title)
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)
                .onSubmit { onSubmit(title) }
            Text("Titles are searchable and are not encrypted, even on locked cards.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 240, alignment: .leading)
            Button("Save") { onSubmit(title) }
                .keyboardShortcut(.defaultAction)
        }
        .padding(16)
    }
}

/// Adds hex-string initialization to SwiftUI's Color.
extension Color {
    /// Creates a color from a hex string like "E14C4C".
    /// - Parameter hex: A 6-digit RRGGBB hex string.
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
