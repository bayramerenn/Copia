import SwiftUI
import UniformTypeIdentifiers

/// Carries the identity of the card drag in progress within the panel; because
/// the pasteboard type is dynamic and not recognized, the identity is shared here.
@MainActor
enum DragSession {
    /// Identifier of the clip item currently being dragged within the panel, or nil when no drag is active.
    static var draggedItemID: String?
}

/// A single category tab in the header strip. Clicking it filters; dropping
/// a card onto it assigns the item to that category.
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

    /// True while a drag is hovering over the chip, used to highlight the drop target.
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
        .onDrop(of: [UTType.item], isTargeted: $isDropTarget) { _ in
            // Recognize a drag originating inside the panel via DragSession.
            guard let id = DragSession.draggedItemID else { return false }
            DragSession.draggedItemID = nil
            onDropItem(id)
            return true
        }
    }
}

/// The new-category form opened from the "+" button: name + color selection.
struct NewBoardPopover: View {
    /// Called with the entered name and selected color hex when a new board is created.
    let onCreate: (String, String) -> Void

    /// The board name being typed by the user.
    @State private var name = ""
    /// The currently selected color hex, defaulting to the first palette entry.
    @State private var selectedColor = Board.palette[0]

    /// Builds the new-board form with a name field, color swatches, and a create button.
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New Board")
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
            Button("Create", action: create)
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(16)
    }

    /// Validates the trimmed name and forwards it with the selected color to `onCreate`.
    private func create() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        onCreate(name, selectedColor)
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
