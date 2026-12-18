import SwiftUI
import UniformTypeIdentifiers

/// Carries the identity of the card drag in progress within the panel; because
/// the pasteboard type is dynamic and not recognized, the identity is shared here.
///
/// The id is set on every mouse press: to the card under the pointer for a press
/// inside Copia, and to nil for a press in another app. Every drag starts with a
/// press, so the id always belongs to the drag in progress. Two simpler options
/// failed: SwiftUI gives no callback when a drag ends outside the panel, so an id
/// set only when a drag starts could outlive it and be picked up by a later,
/// unrelated drop; and SwiftUI may reuse a card's earlier drag provider without
/// running `onDrag` again, so the drag start cannot reliably set the id either.
@MainActor
enum DragSession {
    /// Identifier of the clip item currently being dragged within the panel, or nil when no drag is active.
    static var draggedItemID: String?

    /// Identifier of the card under the pointer, kept current by the cards' hover
    /// handlers; nil when the pointer is over no card.
    static var hoveredItemID: String?

    /// Event monitors that clear `draggedItemID`; installed once by `startTracking()`.
    private static var monitors: [Any] = []

    /// Installs monitors that reset the dragged card on every mouse press: to the
    /// hovered card for a press in Copia, to nil for a press in another app. Mouse
    /// monitors need no Accessibility permission. Calling it again does nothing.
    static func startTracking() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { event in
            draggedItemID = hoveredItemID
            return event
        }) {
            monitors.append(local)
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { _ in
            MainActor.assumeIsolated { draggedItemID = nil }
        }) {
            monitors.append(global)
        }
    }
}

/// A single category tab in the header strip. Clicking it filters; dropping
/// a card onto it assigns the item to that category. Reordering board chips is
/// handled by the strip that hosts them (see `PanelView`).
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
        .onDrop(of: [UTType.item], delegate: BoardChipDropDelegate(
            isDropTarget: $isDropTarget, onDropItem: onDropItem))
    }
}

/// Handles a card dropped on a board chip: the card is assigned to the board.
private struct BoardChipDropDelegate: DropDelegate {
    /// Highlight flag of the target chip; set while a card hovers.
    @Binding var isDropTarget: Bool
    /// Called with the dropped card's identifier.
    let onDropItem: (String) -> Void

    /// Accepts only card drags that started inside the panel.
    /// - Parameter info: The drop information.
    /// - Returns: Whether the drop is accepted.
    func validateDrop(info: DropInfo) -> Bool {
        DragSession.draggedItemID != nil
    }

    /// Highlights the chip while a card hovers over it.
    /// - Parameter info: The drop information.
    func dropEntered(info: DropInfo) {
        isDropTarget = true
    }

    /// Clears the highlight when the drag leaves the chip.
    /// - Parameter info: The drop information.
    func dropExited(info: DropInfo) {
        isDropTarget = false
    }

    /// Shows a copy cursor while a card hovers.
    /// - Parameter info: The drop information.
    /// - Returns: The proposal for the current drag.
    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .copy)
    }

    /// Assigns the dropped card to the chip's board.
    /// - Parameter info: The drop information.
    /// - Returns: Whether the drop was handled.
    func performDrop(info: DropInfo) -> Bool {
        isDropTarget = false
        guard let id = DragSession.draggedItemID else { return false }
        DragSession.draggedItemID = nil
        onDropItem(id)
        return true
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
