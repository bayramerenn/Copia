---
purpose: Summarizes where copied items are stored, how they are searched and when they are deleted.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-20
---

# Storage and search

## What is where

- **Database:** `~/Library/Application Support/Copia/paste.sqlite`. Opened with GRDB's `DatabaseQueue` (a single connection, writes in order). Setup and schema: `Copia/Storage/Database.swift`.
- **Large content (blob):** images, RTF/HTML and the encrypted files of locked items live under `.../Copia/blobs/`. The database holds only the relative path (`blobs/<uuid>.<extension>`). See `Copia/Storage/BlobStore.swift`, decision: [[blob-store]].
- **Thumbnails:** next to each PNG image there is a `<uuid>.thumb.jpg` at most 640 pixels wide. The panel reads this, not the full image; this is why scrolling is smooth with large screenshots. It is written at capture, or generated on first display if missing. An in-memory cache of at most 40 MB is kept, the excess is dropped. No thumbnail is kept for a locked image: when it is locked the file and the in-memory copy are deleted, and the thumbnail of an unlocked locked image lives only on the card itself. At launch, half-finished temporary files and thumbnails whose image was deleted are cleaned up. See `Copia/Storage/ThumbnailStore.swift`, `Copia/UI/ThumbnailCache.swift`.
- **All reads/writes:** `Copia/Storage/ClipRepository.swift`. Models: `Copia/Storage/ClipItem.swift`, `Copia/Storage/Board.swift`.
- At launch `PRAGMA secure_delete = ON` runs: deleted data is overwritten with zeros in the file. It exists so that the old plain text of an item that gets locked does not remain in the file's free pages. Do not remove it.

## Migration discipline

- The schema is built with versioned migrations (`AppDatabase.migrator`).
- **Rule:** never change a migration that has been released; add a **new** migration for every schema change. The database on users' disks has already run the old migrations; if you edit an old one, it never runs on those machines or the schema diverges.
- If the FTS table needs a new column, the table is dropped and rebuilt (example: the migration that made titles searchable). Do this as a new migration too.

## Deduplication (contentHash)

- A SHA-256 digest (`contentHash`) is computed from each item's content (`Copia/Clipboard/PasteboardReader.swift`).
- `insert` compares only with the **most recently used** item: if it is the same, no new record is created, the old one's `lastUsedAt` is updated and the newly written blob file is deleted (so no orphan file remains). So only consecutive identical copies merge; if another copy comes in between, a new record is created.
- The digest of locked items is random (`locked:<uuid>`); this prevents short secrets from being found from the digest by brute force. So a locked item never deduplicates with anything. See [[locked-items]].

## Search (FTS5)

- FTS5 is SQLite's full-text search module. The `clipItem_fts` table is tied to `clipItem` with triggers; title, content, preview and source app name are searched. Decision: [[fts5-search]].
- Prefix search is done: "keyc" → "Keycloak".
- If the query has no letters FTS can index (like "://", "@"), it falls back to a plain `LIKE` substring search; `%` and `_` are escaped.
- **Filter tokens** (the chips in the search bar): kind, app, board (`Copia/UI/SearchToken.swift`). In SQL they are applied **before** `LIMIT`, otherwise matches get cut off.
- Ordering is the same everywhere: pinned first, then most recently used. Search and the normal list must share this order.
- The text columns of locked items are empty, so they do not show up in search; **their titles, however, are not encrypted and are searchable**.

## Retention

- The default is "forever" ([[unlimited-history]]); the user can pick days/weeks/months/years (`Copia/Support/AppSettings.swift`).
- Cleanup (`prune`) runs at app launch and after every new capture (`Copia/App/AppDelegate.swift`).
- **Survivors:** pinned items and items assigned to a board are never deleted ([[board-items-kept]]). Age is measured by `createdAt`, not by `lastUsedAt`.
- The blob file of every deleted record is deleted too.

## Pitfalls

- The blob path must always be kept relative; if you write an absolute path it breaks when the username/directory changes.
- Every path that deletes a record must delete its blob too; otherwise orphan files pile up in the `blobs/` folder. All deletions go through a single helper in `ClipRepository`; that helper also deletes the thumbnail (file and memory).
- "Delete history" (`deleteAll`) comes in two kinds: one protects pinned and board items like retention cleanup does, the other (only in Settings) deletes everything. Details: [[boards]].

**Related pages:** [[architecture]], [[clipboard-capture]], [[boards]], [[locked-items]], [[privacy]], [[fts5-search]], [[blob-store]], [[unlimited-history]], [[board-items-kept]]
