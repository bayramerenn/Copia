---
purpose: Describes what boards (pinboards) are, how they work and how they relate to history cleanup.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-18
---

# Boards

## What

A board is a colored category the user creates to group items (like "Customer A", "SQL snippets"). It appears as a chip in the panel's top strip; the very first "Clipboard History" chip is the whole history with no board.

- Model: `Copia/Storage/Board.swift` (name, color, creation time, secure or not, order in the strip).
- An item belongs to **at most one** board (`ClipItem.boardId`). The item is not copied, only tagged; it keeps showing in history too.
- Operations: `Copia/Storage/ClipRepository.swift` (create, update, delete, assign). UI: `Copia/UI/BoardChip.swift`, `Copia/UI/PanelView.swift`, state: `Copia/UI/PanelViewModel.swift`.

## Color, renaming

- Colors are chosen from a fixed palette of 8 (`Board.palette`), stored as hex without a leading `#`.
- In the chip's right-click menu, "Edit Board…" changes name, color and the secure setting in a single form; "Delete Board" deletes the board.
- **Deleting a board does not delete its items**; their assignments are just cleared and they stay in history.
- While the form is open the panel's keyboard shortcuts are turned off (`isModalOpen`), otherwise typed letters go to the search.

## Drag and drop

- When a card is dropped on a chip, it is assigned to that board; dropping on the "Clipboard History" chip removes the assignment.
- Because a macOS drag carries no identity, the dragged item's identity is kept in `DragSession.draggedItemID` (`Copia/UI/BoardChip.swift`). The identity is re-determined on every mouse press: the card under the cursor when pressed in Copia, empty when pressed in another app. Why (2026-12-18): when the identity was written only as the drag began, a leftover from a drag dropped outside could assign the wrong card to a board on a later unrelated drop; SwiftUI also may not run the start code on the second drag of the same card, so tying the identity to drag start broke re-dragging.
- While dragging, a small card appears right under the cursor; the chips stay open. Because SwiftUI aligns the preview to the center of the card, the preview is a transparent canvas centered on the card and expanded at its edges, and the small card is placed under the cursor on the canvas (`Copia/UI/ClipCardView.swift`, `dragPreview`). A small fixed preview stayed far from the cursor, and a card-sized preview covered the chips (2026-12-18).
- A card's click area is limited to its own rounded frame. A very wide image scaled up to card height overflowed the card and, even though it was clipped in drawing, took the clicks from the neighboring cards: pressing the card on the left dragged this card (2026-12-18).
- The strip stays as wide as the chips as long as they fit; when there is no room it gets shorter and scrolls sideways (until 2026-12-18 it was limited to 400 pt).
- **Ordering:** Board chips are ordered not with macOS drag and drop but with the strip's own gesture tracking (`Copia/UI/PanelView.swift`, "Board reordering"). The held chip moves with the cursor and swaps places with its neighbor when it passes the neighbor's middle; the order is saved on every swap, so it stays consistent even if the drag is abandoned halfway. The right-click menu also has "Move Left / Move Right". The "Clipboard History" chip always stays first and cannot be dragged. A new board is added at the end of the strip. Decision: [[board-ordering]].
- If the same drag is dropped outside the panel (into another app), the content is pasted there. A locked item **cannot be dragged** out (an empty provider is returned), but it can be dropped on a board.

## Secure boards

- Every item dropped on a board with "Lock items on this board" on is locked automatically (encrypted). Locking does not ask for Touch ID. See [[locked-items]].
- Making an existing board secure afterwards immediately locks **all** items in it.
- Turning security off does **not** unlock items; they stay locked and have to be unlocked one by one with ⌘L.
- A small lock icon on the chip shows a secure board.

## Relationship with retention

- Automatic cleanup **does not touch** an item assigned to a board; like pinned items it is permanent. Decision: [[board-items-kept]].
- "Delete history" also protects board items: "Clear History…" in the panel (asks for confirmation) and "Keep pinned and board items, erase the rest" in Settings do not touch pinned and board cards. Only "Erase everything…" in Settings also deletes board cards; the boards stay, empty. Until 2026-12-18 both deletes deleted board items.

## Search and filter

- While a board is selected, the list and search are limited to that board; a board token can also be added to the search bar. See [[storage-and-search]].
- You can move between board chips with a shortcut (after the last one it returns to "Clipboard History"). Shortcut: [[settings-and-shortcuts]].

**Related pages:** [[panel-and-pasting]], [[storage-and-search]], [[locked-items]], [[settings-and-shortcuts]], [[board-items-kept]], [[unlimited-history]]
