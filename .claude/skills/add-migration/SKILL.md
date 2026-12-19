---
name: add-migration
description: Adds a safe schema change to the Copia database (GRDB + FTS5). Use it when a new column, table, index or FTS change is needed.
---

# Add a migration

The database holds the owner's real clipboard history (`~/Library/Application Support/Copia/paste.sqlite`). If it is corrupted, there is no way back.

## Rules

1. **Never touch an old migration.** In `Copia/Storage/Database.swift`, only add a new `registerMigration` at the very end of `AppDatabase.migrator`. The name format is the same as the existing ones: `vN-short-name` (for the latest name run `grep registerMigration Copia/Storage/Database.swift`).
2. **It must work with existing data.** A new column must either allow `NULL` or have a default value. If a step is needed to fill old rows, do it inside the same migration.
3. **Don't forget FTS.** If you change a searchable field, verify that the FTS table and its triggers stay up to date. The plaintext fields of locked items must stay empty; if you add a new text field, it must also be cleared when locking (see `wiki/topics/locked-items.md`).
4. **Model and repository:** Update the `ClipItem` / `Board` coding keys and the `ClipRepository` queries in the same commit. Every new element gets an English `///` documentation comment.
5. **No way back:** After GRDB has applied the new migration, an older version may fail to open the database. Tell the owner (in Turkish).

## Trying it

1. Build (the `build-and-try` skill).
2. Before opening it with the real database, ask the owner (in Turkish) and suggest a backup: `cp -R ~/Library/Application\ Support/Copia <scratchpad>/copia-backup` (get approval).
3. On launch, check that the migration passes without errors, the old items are visible, and search and locked items work.

## Wiki

- `wiki/topics/storage-and-search.md`: don't write the column list; write only the new behavior and why.
- If the schema change contains a decision, open a page under `wiki/decisions/`.
- A `wiki/log.md` entry.
