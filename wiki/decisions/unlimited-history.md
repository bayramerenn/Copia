---
purpose: Records the decision that clipboard history is never deleted by default.
type: decision
status: active
date: 2026-12-16
sources: ["[[CLAUDE|CLAUDE.md]]", "commit 06649da"]
updated: 2026-12-17
---
# History is kept forever by default

**Decision:** The default of the `historyRetention` setting was changed from "one month" to "forever" (`Copia/Support/AppSettings.swift`). No item is deleted automatically unless the user picks a shorter period (days, weeks, months, years) in Settings.

**Why:**
- According to the commit message, the aim is that items aren't pruned without the user asking. The value of a clipboard manager is being able to find old content again.
- The choice of users who had already picked their own period is kept. Only the default changed.

**Known inconsistency:** The README still says "old items are pruned automatically". That is true only if the user picked a period (see [[open-questions]]).

**Related later decision:** The same day it was decided that pruning never touches items on boards (see [[board-items-kept]]). Pinned items were already protected from the start.

**Rejected options:** The previous default, "one month", was abandoned. Whether another intermediate value was considered is not recorded.

**Related pages:** [[storage-and-search]], [[settings-and-shortcuts]], [[fts5-search]], [[blob-store]]
