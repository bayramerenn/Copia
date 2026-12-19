---
purpose: Records the decision to encrypt sensitive items with a Secure Enclave key and open them with Touch ID.
type: decision
status: active
date: 2026-12-16
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit 829be9c"]
updated: 2026-12-17
---
# Locked items with Touch ID

**Decision:** The user can lock an item (⌘L or the card menu) or drop it onto a "secure board". A locked item is encrypted with ECDH P-256 + AES-GCM (`Copia/Security/SecureVault.swift`). The private key lives in the Secure Enclave behind `.userPresence` protection. Opening needs Touch ID or the login password. Optionally, opening the whole panel can also be tied to Touch ID.

**Why:**
- Locking uses only the public key. This way, actions like dropping onto a secure board can happen without asking the user anything. Authentication is needed only when reading.
- The plain-text columns of a locked item are cleared. So it also drops out of the FTS index, and its blob is replaced with an encrypted `.sealed` file.
- SQLite `secure_delete` was turned on, so deleted plain text doesn't linger in free pages on disk.
- `Copia/Security/SecuritySession.swift` stays open for an adjustable time after a single authentication. It locks again on screen lock, screen saver, sleep or user switch. So Touch ID isn't asked again on every item.

**Side decisions from the same commit:**
- The first click on a hidden locked item only reveals it, the second click pastes.
- A pasted locked item is written to the clipboard marked "concealed" and is cleared after 60 s by default.
- Turning off the Touch ID setting for opening the panel also asks for Touch ID.
- ⌘V is not sent to Finder (see [[no-paste-into-finder]]).

**Known limit:** On Macs without a Secure Enclave, the private key is kept in the login keychain. This is weaker: it protects against other apps, not against the app's own process (stated in a note in the code). Card titles are not encrypted on locked cards either (see [[board-items-kept]]).

**Rejected options:** Not recorded. (There is no discussion of options such as keeping a symmetric key directly in the keychain. The reason for the public/private key split is the "lock without asking" need above.)

**Related pages:** [[locked-items]], [[privacy]], [[boards]], [[sandbox-disabled]], [[fts5-search]]
