---
purpose: The answer to "Where are we?"; the project's current stage, what is done and what is next.
type: status
updated: 2026-12-21
---
# Where are we?

**Current stage:** Copia is a working menu bar clipboard manager with its features largely complete. The core flow (capture → storage → search → panel → pasting) was ready in July 2026. On 16 December 2026 the search/blob bugs were fixed, history was made permanent by default, and locked items with Touch ID and card titles were added. The version number is still 1.0. The first release, 1.0.0, was published on 20 December 2026, signed and notarized; in-app updating works. There are 39 unit tests. The product is advanced in development and at the start on the publishing side.

## Done

- README: logo header with a download link and a new panel screenshot made from sample data (2026-12-21; renamed to `docs/panel-1.1.png` so caches show the new one).
- Update card in the top-right corner, permission guide (card, panel banner, Settings button), first-launch welcome window, bilingual "what's new" after updates (2026-12-21). [[distribution]], [[panel-and-pasting]]
- Copia checks for updates about once a day by default and asks before installing (2026-12-20). [[distribution-and-updates]]
- **1.1.0 released** (2026-12-20): locked-item editing and the panel position fixes. The owner updated from 1.0.0 to 1.1.0 with "Check for Updates…": the first end-to-end Sparkle update worked. [[distribution]]
- The panel remembers where the user moved or resized it and stays inside the screen; the default is full width at the bottom edge, 328 pt tall; it can be made smaller (2026-12-20, the owner tried it). [[panel-and-pasting]]
- Locked text, rich text and link cards can be edited after Touch ID; the edit is encrypted again right away (2026-12-20). [[locked-items]]
- Automatic clipboard capture: plain text, rich text, image, file, URL. Password managers' "concealed" content and selected apps are skipped. [[clipboard-capture]], [[changecount-polling]], [[privacy]]
- The non-focus-stealing panel opened with ⌘⇧V. The selected item is pasted into the previous app. Without Accessibility permission it is only copied. [[panel-and-pasting]], [[non-activating-panel]], [[no-paste-into-finder]]
- Prefix search with FTS5 and type/app/board filters. There is a LIKE fallback. [[fts5-search]], [[storage-and-search]]
- Local SQLite and blob store. No network. [[local-only-data]], [[blob-store]]
- Boards: creating, drag and drop, editing name/color, deleting, ordering the chips by dragging or with the right-click menu (the owner tested it on 2026-12-18). Items on a board are not pruned. [[boards]], [[board-items-kept]]
- Pinning, editing a text item, card title. [[panel-and-pasting]]
- Retention period setting. Default "unlimited". [[unlimited-history]], [[settings-and-shortcuts]]
- Locked items with Touch ID, secure boards, optional app lock. [[touch-id-lock]], [[locked-items]]
- Configurable shortcuts, launch at login, menu bar icon. [[settings-and-shortcuts]], [[menu-bar-agent]]
- Project wiki, commit hook (makes the log and status pages mandatory), skills and auditor agents (2026-12-17). [[wiki-obsidian]], [[skills-and-agents]]
- Password-encrypted iCloud backup and restore (2026-12-17). The owner set the password, the first backup was taken. [[backup]], [[encrypted-icloud-backup]]
- The Settings window now always opens in front and on the current desktop space; ⌘, works in the panel (2026-12-17). [[own-settings-window]]
- Locked cards go into the backup without Touch ID: when locking, a second encrypted copy that opens with the backup password is kept (2026-12-17). A copy of the owner's locked card was prepared, and "Back Up Now" ran without asking for Touch ID. [[backup]]
- No new backup is taken if nothing changed since the last one (2026-12-17). [[backup]]
- Deletions became safe: "Clear History" in the panel asks for confirmation and protects pinned/board cards, "Keep pinned…" in Settings also protects board cards, plain ⌫ no longer deletes a card (only ⌘⌫) (2026-12-18). [[panel-and-pasting]], [[boards]]
- Dragging a card onto a board was fixed: a card left over from an old drag can no longer be assigned to the wrong board, the same card can be dragged again and again, a small card shows under the cursor while dragging and it does not close the chips, a card with a wide image no longer steals the clicks of the cards next to it; the board strip opens to the panel width (2026-12-18, Claude tested it on screen). [[boards]]
- The vault key is no longer regenerated silently: if the public key file is lost it is derived again from the private key, if the private key cannot be read locking fails and a warning shows in the panel; a locked card that cannot be opened also gives a warning (2026-12-19). [[locked-items]]
- The UI no longer freezes when a large image is copied: conversion, summary and writing happen in the background, copies are processed in order (2026-12-20). [[clipboard-capture]]
- Scrolling on image cards became smooth: the panel reads the small thumbnail stored on disk instead of the full image; the thumbnail of a locked or deleted image is deleted too (2026-12-20). [[storage-and-search]]
- Resetting or re-recording the "Copy selected" shortcut in Settings no longer hijacks the system ⌘C (2026-12-20). [[settings-and-shortcuts]]
- If startup fails Copia no longer stays half-working; it shows a "Copia could not start" alert and quits (2026-12-20). [[architecture]]
- On first launch Copia asks once "launch at login?"; the question does not appear on older installs (2026-12-20). [[settings-and-shortcuts]]
- Without Accessibility permission the permission window appears once per launch, not on every paste (2026-12-20). [[panel-and-pasting]]
- A locked card that has not been unlocked is now also stopped at the pasting and copying layer; ⌘V is not sent (2026-12-20). [[locked-items]]
- If the encrypted file of a locked card is missing a warning now appears, its text is still shown (2026-12-19, tested with the owner's Touch ID). [[locked-items]]
- Image loss while locking was fixed; copies that password managers mark as Transient and AutoGenerated are no longer saved either (2026-12-19). [[locked-items]], [[clipboard-capture]]
- The Copia panel is hidden from screen sharing; someone connected through AnyDesk no longer sees the panel (2026-12-19, the owner tested it). In addition, card contents are hidden automatically while the screen is shared or someone is connected remotely (2026-12-20, the owner tested it with AnyDesk). [[remote-desktop]]
- The panel is no longer cut off at 50 cards, older cards load as you scroll; the top strip shows the total card/result count (2026-12-19, the owner tested it). [[panel-and-pasting]]
- In the panel the mouse wheel scrolls the cards sideways; it also works with Logitech's smooth scrolling (2026-12-19, the owner tested it). [[panel-and-pasting]]
- A backup is now taken at most every 6 hours; backups of the last 24 hours are kept in full, older ones are kept as one backup per day for 7 days (2026-12-18). [[backup]]
- README and CONTRIBUTING updated: missing shortcuts (⌘L, ⌘R, ⌘,), the unlimited history default, screen sharing privacy, the `Security` and `Backup` folders, contribution rules (2026-12-20).
- An installation section was added to the README: downloading the latest release and dragging it to Applications, Accessibility permission, self-updating (2026-12-20).
- **1.0.0 published** (2026-12-20): Developer ID signed, notarized; downloadable from the `Copia-releases` repo, the appcast is live. Installed on the owner's Mac; pasting, a Touch ID locked card and "Check for Updates…" worked (the owner tested it). [[distribution]]
- Unit tests added: migration, record store, search, backup encryption, escrow, thumbnails; 39 tests, without touching real data (2026-12-20). [[distribution]]
- Distribution infrastructure: release script for Developer ID signing and notarization, Hardened Runtime, in-app updating with Sparkle (off until the key is entered), the decision for a separate public release repo (2026-12-20). [[distribution-and-updates]]
- The three duplicate PNGs ending in " 1" in the app icon set were removed; the icon set now uses the original files (2026-12-20).
- New app icon: a "C" made of metal cards on a dark background; the icon set was regenerated from scratch. The menu bar icon was also turned into a one-color silhouette of the logo (2026-12-20, seen in the menu bar with the test identity). [[app-icon]]
- Open source preparation: rename, English code, README, CONTRIBUTING, MIT. [[open-source-copia]], [[english-code-language]]
- The whole repository is in English, wiki and file names included; Turkish stays only in chat (2026-12-20). [[english-only]]

## Next

> The following were derived only from gaps seen in the repo. There is no TODO/FIXME in the code at all. Order and priority are **waiting for the owner's confirmation**.

- **Postponed backup tests (the owner said "we'll do it later", 2026-12-17):** (1) restoring on a new Mac or a second user account; seeing that the backup password and the escrow key are set up there automatically, (2) restoring from a backup file that iCloud keeps only in the cloud. [[backup]], [[open-questions]]

- [[open-questions]] → "Risks in the code": the owner decides which ones get fixed.

## Waiting on the owner

Everything that is waiting for a decision or work from the owner is on the [[open-questions]] page.
