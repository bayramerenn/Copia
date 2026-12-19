---
purpose: The map of the wiki. Every page is listed here with a one-line summary; when Claude looks for something it reads this page first.
type: index
updated: 2026-12-20
---

# Copia wiki

Copia's shared memory: what we did, why we did it, what our rules are, where we left off. Claude writes and updates the wiki, the owner reads it. If the owner writes thoughts on the [[inbox]] page, Claude works them into the wiki in the next session.

The working rules are in [[CLAUDE|CLAUDE.md]] (in English). The repository is public; no secret information is written to the wiki.

## Start

- [[status]]: Where we are, what is next.
- [[log]]: Chronological record. New entries are added at the bottom, old ones are not changed.
- [[open-questions]]: Topics waiting for the owner's decision and risks in the code.
- [[inbox]]: The owner's notes. Claude reads and processes them.

## Topics

- [[product]]: What Copia is, who it is for, which principles are not compromised.
- [[architecture]]: Components, the wiring in `AppDelegate`, the data flow from copying to pasting.
- [[clipboard-capture]]: Clipboard polling, skipping content we wrote ourselves, type priority, concealed content and ignored apps.
- [[panel-and-pasting]]: The non-focus-stealing panel, ⌘V into the previous app, copy-only without permission, keyboard, search and cards.
- [[settings-and-shortcuts]]: Setting groups, the global shortcut, the "⌘C only while the panel is open" rule, launch at login.
- [[storage-and-search]]: SQLite/GRDB, only adding new migrations, deduplication, FTS5 search, retention cleanup, blob files.
- [[boards]]: The model of boards, colors, drag and drop, secure boards, relation to cleanup.
- [[locked-items]]: Encryption with the Secure Enclave, Touch ID, session duration, sealed files, app lock.
- [[backup]]: Password-encrypted iCloud backup, when it is taken, restore.
- [[privacy]]: Local-only operation, what must never be stored or logged, rules that must not be broken.
- [[remote-desktop]]: Hiding Copia's content from the other side in remote desktop sessions such as AnyDesk; what is known and the precautions.
- [[distribution]]: The release path, the owner's one-time setup jobs, the path to follow if it ever becomes paid.
- [[skills-and-agents]]: Skills and agents for recurring jobs; which one when.

## Decisions

| Decision | Date | Summary |
| --- | --- | --- |
| [[tech-stack]] | 2026-07-11 | Swift, AppKit+SwiftUI, GRDB, KeyboardShortcuts, Defaults, macOS 14; no DI container. |
| [[sandbox-disabled]] | 2026-07-11 | App Sandbox is off for synthetic ⌘V and Accessibility; the Mac App Store path is practically closed. |
| [[changecount-polling]] | 2026-07-11 | Since there is no clipboard notification, `changeCount` is polled every 0.4 s. |
| [[non-activating-panel]] | 2026-07-11 | The panel is a non-focus-stealing `NSPanel`; the previous app is stored for pasting. |
| [[local-only-data]] | 2026-07-11 | All data stays on the Mac; no network, account, telemetry or sync. |
| [[fts5-search]] | 2026-07-11 | Prefix search with FTS5; LIKE fallback for queries that cannot be indexed (2026-12-16). |
| [[blob-store]] | 2026-07-11 | Images and rich text are in the `blobs/` folder, not in the database; images are converted to PNG. |
| [[open-source-copia]] | 2026-07-11 | The name went from Paste back to Copia, prepared for open source under the MIT license. |
| [[english-code-language]] | 2026-07-11 | Code comments and repository documents are in English; a `///` doc comment is mandatory on every element. |
| [[menu-bar-agent]] | 2026-07-11 | No Dock icon, lives in the menu bar; the panel is shown when reopened. |
| [[unlimited-history]] | 2026-12-16 | The default retention period was changed from one month to "unlimited". |
| [[touch-id-lock]] | 2026-12-16 | Locked items are encrypted with a Secure Enclave key and opened with Touch ID; secure boards and app lock. |
| [[no-paste-into-finder]] | 2026-12-16 | If the target is Finder, ⌘V is not sent, the item is only copied. |
| [[board-items-kept]] | 2026-12-16 | Items on boards are not deleted by cleanup; card titles are not encrypted. |
| [[board-ordering]] | 2026-12-17 | Board chips are ordered by dragging; the order is in the database, Clipboard History is fixed. |
| [[wiki-obsidian]] | 2026-12-17 | The project memory is in Obsidian, with the LLM Wiki layout; written in English since 2026-12-20 (see [[english-only]]). |
| [[encrypted-icloud-backup]] | 2026-12-17 | Clipboard and cards are encrypted with a backup password and backed up to iCloud Drive; at most every 6 hours; the last 24 hours in full, older ones kept as one backup per day for 7 days. |
| [[own-settings-window]] | 2026-12-17 | Copia opens the Settings window itself, not a SwiftUI scene; it opens in the current desktop space and in front. |
| [[app-icon]] | 2026-12-20 | Icon: a "C" made of metal cards on a dark background; purple and pastel gradients were deliberately rejected. |
| [[distribution-and-updates]] | 2026-12-20 | Developer ID + notarization; releases in a separate public release repo; in-app updating with Sparkle; local release script. |
| [[english-only]] | 2026-12-20 | The whole repository, the wiki included, is in English; file names are English too. |

## Raw sources

These files are the real source. The wiki summarizes them but does not replace them. If a contradiction appears, the raw source is right and the wiki is fixed.

- [[README]]: Features, shortcuts, installation.
- [[CONTRIBUTING]]: Contribution rules and folder layout.
- [[CLAUDE|CLAUDE.md]]: Architecture and working rules.
- Code: `Copia/` (migrations are in `Copia/Storage/Database.swift`). Not visible in Obsidian; wiki pages write out the file paths.
