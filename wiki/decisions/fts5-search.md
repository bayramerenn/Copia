---
purpose: Records the decision to search with SQLite FTS5 and the LIKE fallback for when FTS5 isn't enough.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit ccfe603", "commit 34cd3d2"]
updated: 2026-12-17
---
# Search with FTS5

**Decision:** Search uses prefix matching on an FTS5 virtual table kept in sync with the `clipItem` table through triggers ("keyc" → "Keycloak"). The query is in `Copia/Storage/ClipRepository.swift`. Starting to type in the panel turns straight into a search. There are filter tokens for type, app and board.

**Why:**
- Since history can be kept forever (see [[unlimited-history]]), the row count can grow. A full-text index gives fast results on every keystroke.
- GRDB provides FTS5 synchronization out of the box.

**Later fixes (2026-12-16, ccfe603):**
- The board filter is applied in SQL before the result limit. Before, matches were cut off at the limit.
- Results are ordered like the recently-used list, with pinned items first.
- If the query has no characters FTS5 can index (such as "://" or "@"), it falls back to plain `LIKE` matching.
- Only the item list is re-queried on every keystroke.

**Later change:** With 34cd3d2, card titles were added to the FTS index (the index was rebuilt). Locked items stay out of the index (see [[touch-id-lock]]).

**Rejected options:** Search with `LIKE` alone was not seen as enough on its own and stayed as a fallback. Whether another search engine was considered is not recorded.

**Related pages:** [[storage-and-search]], [[panel-and-pasting]], [[board-items-kept]]
