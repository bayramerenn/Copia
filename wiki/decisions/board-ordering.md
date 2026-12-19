---
purpose: Records the decision that the order of boards in the strip is set by the user dragging them.
type: decision
status: active
date: 2026-12-17
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-18
---

# Decision: Boards are reordered by dragging

**Decision:**
- Board chips swap places by dragging. The order is kept in the `board.sortOrder` column in the database (migration `v5-board-order`); old boards keep their creation order.
- Dragging uses Copia's own gesture tracking (`DragGesture`), not the macOS drag-and-drop system. The held chip moves with the pointer; when its edge passes the middle of a neighboring chip it swaps only with that neighbor, and every swap is saved immediately (2026-12-18).
- The context menu also has "Move Left / Move Right", for anyone who wants to reorder without dragging.
- The "Clipboard History" chip is fixed, always first.
- Backup files carry the order; old backups without an order field still open (their order counts as 0).

**Why:** The owner wanted to change the position of boards by dragging (2026-12-17). The order used to depend only on creation time and could not be changed.

**Rejected options:**
- Saving the order only on drop: if the drag was released outside the panel, the order on screen and the saved order diverged.
- Only "Move Left/Right" in the context menu: the wanted behavior was dragging; the menu stayed only as an extra way.
- macOS drag-and-drop (`onDrag`/`onDrop`): it didn't work on the second drag. SwiftUI reuses the previous drag's data provider, so the dragged board's identity went stale; reordering on drop fixed it but the look was basic (2026-12-17).
- Apple's `reorderable()` API: it requires macOS 27 (deployment target is 14), and when the owner tested it, it was hard to land between two chips and the chip jumped two places at once (2026-12-18).

**Related pages:** [[boards]], [[storage-and-search]].
