---
purpose: Records the decision to keep large content (images, files) in separate files instead of the database.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit ccfe603"]
updated: 2026-12-17
---
# Blob store

**Decision:** Large content such as images and files is written as files to `~/Library/Application Support/Copia/blobs/` by `Copia/Storage/BlobStore.swift`. The database keeps only the path.

**Why:**
- Keeps the SQLite file small and fast. Text and the FTS index don't bloat with large binary data.
- Deduplication uses `contentHash`, but only against the most recent record: if the same content is copied back to back, no new row is created and the old one's `lastUsedAt` is updated. If another copy comes in between, the same content is saved as a new row (and a new blob).

**Later fixes (2026-12-16, ccfe603):**
- When a consecutive copy is detected, the newly written blob file is deleted. Before, orphan files were left in `blobs/`.
- Images are converted to PNG at capture time. Before, TIFF bytes were stored with a `.png` extension and pasted back as if they were PNG.
- The blob of a locked item is replaced with an encrypted `.sealed` file (see [[touch-id-lock]]).

**Rejected options:** Not recorded. (Unknown whether keeping blobs inside SQLite as a BLOB column was considered.)

**Related pages:** [[storage-and-search]], [[clipboard-capture]], [[local-only-data]]
