---
purpose: Records the decision that items placed on a board are never deleted, even when the retention period expires.
type: decision
status: active
date: 2026-12-16
sources: ["[[CLAUDE|CLAUDE.md]]", "commit 34cd3d2"]
updated: 2026-12-17
---
# Board items are not pruned

**Decision:** History pruning (`prune`, `Copia/Storage/ClipRepository.swift`) no longer deletes items assigned to a board. Items left out of pruning: pinned items and items on any board.

**Why:**
- The reason in the commit message: boards should behave like a permanent archive while history can stay short-lived. Even if the user picks a short retention period, the boards they curated with care must not disappear.

**Related decision from the same commit: card titles**
- Cards can be given a title (⌘R or "Rename…"). The title replaces the type label in the card header and is searchable (the FTS index was rebuilt with the title column).
- Titles are not encrypted even on locked cards. The commit message states this as a deliberate choice. The reason is not written down. The likely reason is that a locked card can be found without seeing who it is. Needs the owner's confirmation (see [[open-questions]]).

**Rejected options:** Not recorded.

**Related pages:** [[boards]], [[unlimited-history]], [[storage-and-search]], [[touch-id-lock]], [[fts5-search]]
