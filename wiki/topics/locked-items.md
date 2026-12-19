---
purpose: Explains how locked items are encrypted, how the Touch ID session works and the app lock.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-20
---

# Locked items

## What

A sensitive item is locked with ⌘L or by dropping it on a secure board. A locked item's content is encrypted on disk and does not show up in search; Touch ID (or the login password) is needed to show, paste or copy it. Decision: [[touch-id-lock]].

- Encryption: `Copia/Security/SecureVault.swift`
- Session: `Copia/Security/SecuritySession.swift`
- Lock / unlock / reveal: `Copia/Storage/ClipRepository.swift` (the "Locked items" section at the end of the file)
- UI: `Copia/UI/PanelViewModel.swift`, `Copia/UI/ClipCardView.swift`

## How encryption works

- **ECDH P-256 + AES-GCM** ("envelope encryption"): each encryption generates an ephemeral key pair, a shared secret is derived with the vault's public key, an AES-256 key is derived with HKDF, and the data is sealed with AES-GCM.
- **Locking asks no question:** sealing needs only the public key. This way dragging onto a secure board locks instantly and silently.
- **Unlocking asks for Touch ID:** the private key lives in the Secure Enclave (the secure region on the chip) with the `.userPresence` access condition; nobody, including this app, can use it without the user being authenticated. The `vault-key` file on disk is just a handle that works only on this Mac.
- On Macs without a Secure Enclave the private key lives in the login keychain; the protection is weaker (it protects against other apps, not against this process itself).
- The key files are written under `Application Support/Copia/` with 0600 permissions.
- **The key is never replaced with a new one.** A new key pair is generated only when there is no private key at all (at the first lock). If `vault-public` goes missing or is corrupted, the public key is recovered from `vault-key` without Touch ID and rewritten; if `vault-key` exists but cannot be read, locking fails and a red warning line at the top of the panel says "card could not be locked, still unlocked"; if a locked card cannot be opened, or its encrypted file is missing or unreadable, the same line warns (`PanelViewModel.showError`); if the file is missing, the card's text is still shown. Until 2026-12-19 a missing file was silently ignored and the card opened empty. No clipboard content is written to the warning line. Why: previously, when `vault-public` could not be read, a new pair was written over `vault-key` and the locked cards up to that point silently became unopenable (2026-12-19).

## What happens to the data when locked

- The text and preview are written to the `secret` column as a single encrypted package.
- The plain text columns are **emptied**; this also removes the item from the FTS index.
- The blob file is encrypted and written to a new file with a `.sealed` extension, and the plain blob is deleted. If the blob file exists but cannot be read, locking fails and nothing is deleted (until 2026-12-19 the error was swallowed and the image was deleted without being sealed).
- `contentHash` is replaced with a random value.
- If a backup password is set, a second encrypted copy of the content (`escrow`) is sealed to the backup key; so that backups can carry the card without Touch ID ([[backup]]).
- **The title is not encrypted** and stays searchable. Do not write secrets in a title.
- A locked text, rich text or link item can be edited (2026-12-20): Touch ID first, the editor shows the decrypted copy from memory, and Save seals the new text (and RTF) right away and renews the escrow copy; nothing plaintext reaches the database, the search index or disk. The editor window is hidden from screen sharing, copies and drags out of it are marked concealed so Copia does not store them, Writing Tools are off for it, and it closes (without saving, with a message) when the session locks, sharing starts, or the item is locked, unlocked or deleted meanwhile. See `ClipRepository.updateLockedText` and `PanelViewModel.beginEdit`.

## Session (SecuritySession)

- One successful authentication keeps the session open for the duration set in Settings (1 / 5 / 15 min). During this time locked items can be shown and pasted without asking again (the authenticated `LAContext` is given to the vault).
- The session locks **immediately** when the time runs out, the screen locks, the screen saver starts, the display sleeps or the Mac sleeps.
- When it locks, a notification is posted and the decrypted content in memory (`revealed`) is discarded. Decrypted content is never written to disk.

## Pasting

- `Paster.paste` and `Paster.copy` do nothing on a locked card that has not been opened; the panel already does not send it, but this is so that if a new shortcut bypasses this layer it does not paste the old clipboard with ⌘V (2026-12-20).
- When decrypted content is written to the clipboard, the `ConcealedType` marker is added; so other clipboard managers (and Copia itself) do not save it.
- If "Clear the clipboard 60 seconds after pasting" is on (default), after 60 s the clipboard is cleared if it is still the same.

## App lock

- If "Require Touch ID to open Copia" is on, the session must be open to open the panel; when the session locks the panel closes (`Copia/UI/ClipboardPanel.swift`).
- **Turning this setting off** also asks for Touch ID; so that someone at an unlocked Mac cannot turn it off silently (`Copia/UI/SettingsView.swift`).

## Pitfalls

- If the vault key is lost (file deleted, moved to another Mac, restoring from a backup onto another machine), locked items **cannot be recovered** from the vault. The only way to recover is the password-encrypted iCloud backup ([[backup]]).
- The Touch ID prompt takes window focus; the panel asks for focus back when the prompt closes and does not close from outside clicks while the prompt is open (`isAuthenticating`).
- The first byte of the encrypted format is the version number. If you change the format, bump the version and keep reading the old version.

**Related pages:** [[backup]], [[boards]], [[privacy]], [[storage-and-search]], [[panel-and-pasting]], [[settings-and-shortcuts]], [[touch-id-lock]], [[local-only-data]]
