---
purpose: Summarizes when the encrypted iCloud backup is taken, how it is encrypted and how restore works.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-18
---
# Backup

## What

Copia writes boards and cards to a password-encrypted file and puts it in the iCloud Drive › "Copia Backups" folder. If the Mac is lost or replaced, it is restored from this file. Decision: [[encrypted-icloud-backup]].

- Engine: `Copia/Backup/BackupService.swift`
- Backup password: `Copia/Backup/BackupPasswordStore.swift` (login keychain)
- Key for the second encrypted copy: `Copia/Backup/BackupEscrow.swift`
- Automatic backup: `Copia/App/AppDelegate.swift` ("Auto-backup" section)
- Settings screen: `Copia/UI/SettingsView.swift` (Backup section)

## When it is taken

- **At most every 6 hours**, only if a backup password is set and iCloud Drive is on (until 2026-12-18 it was once a day).
- It is checked at launch and every hour, and taken automatically when due; Touch ID is not needed.
- Exception: if there is a card that was locked before the backup password was set and does not yet have a second copy, the backup waits for one Touch ID approval. At that approval the missing second copies are prepared, and after that it is without questions again.
- "Back Up Now" in Settings takes a backup at any time (asks for Touch ID if needed).
- The automatic backup runs in the background, does not lock the panel; on error it only writes a log and asks the user nothing.
- **Thinning:** all backups from the last 24 hours are kept; for each of the last 7 days among older ones, the newest backup of that day is kept and the rest are deleted. Files whose name does not match Copia's naming format are not touched. Why: with a backup every 6 hours, a plain "last 7 backups" would keep only two days of history; keeping 28 backups was found to be too many (2026-12-18).
- **No backup is taken if nothing changed.** A content fingerprint (SHA-256) of every backup is stored; if it is the same, the file is not written. Otherwise identical backups would delete different older backups through thinning. Merely using a card (`lastUsedAt`) does not count as a change. Locked cards are compared by their second copies, Touch ID is not needed. If no backup is left in the folder at all, a backup is taken even if the content is the same.

## Encryption

- The password is turned into an AES-256 key with PBKDF2-HMAC-SHA256 (random salt, 600 thousand rounds); the file is sealed with AES-GCM. The password itself is not written to the file.
- The file header (magic word, salt, round count) is also verified; if the header is tampered with, a "wrong password" error is returned.
- Locked cards sit in the backup as a **second encrypted copy**: when a card is locked, its content is also sealed to a separate key (the escrow key) that opens only with the backup password. The private half of this key sits on disk and in the backup only encrypted with the password; the public half is enough for sealing, so locking still asks no question.
- When the password changes, only the escrow key is re-encrypted with the new password; the copies stay valid. When the password is removed, the key and all copies are deleted.

## Restore

- Boards and cards whose id already exists are skipped; loading the same backup twice produces no duplicates.
- Locked cards are opened from the second copy, inserted and immediately re-locked with this Mac's vault key.
- On a Mac where the backup is not set up (a new Mac), restore also sets up the password and the escrow key on that Mac; the automatic backup there continues right away. This path has not been tried yet.
- Restore does not ask for Touch ID, only for the backup password.

## Pitfalls

- **If the backup password is forgotten, the backup cannot be opened.** The owner was told to save the password in the Passwords app.
- Because the backup password sits in the keychain, the automatic backup runs without asking; changing or removing the password asks for Touch ID.
- If the format version changes, keep reading the old version; backups can be kept for years.

**Related pages:** [[encrypted-icloud-backup]], [[locked-items]], [[settings-and-shortcuts]], [[storage-and-search]], [[privacy]]
