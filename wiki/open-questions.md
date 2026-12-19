---
purpose: Collects the topics waiting for a decision, things to research and the work the project owner has to do, in one place.
type: questions
updated: 2026-12-20
---
# Open questions

## Waiting for a decision

| Topic | Why it matters | What is needed |
| --- | --- | --- |
| Locked card titles | Titles are plain text and searchable on locked cards too ([[board-items-kept]]). If the user writes sensitive information in a title it is not protected. | Confirm that this is a deliberate choice, and show a warning in the UI if needed. |
| Sparkle signing key seen in a screenshot | The private update-signing key appeared in a screenshot sent to the chat (2026-12-20). Abusing it would also need control of the appcast (the GitHub account), so the risk is low. The owner chose not to rotate it for now. | Rotate later if wanted: new key, one release signed with the old key carrying the new public key ([[distribution]]). |
| The `paste.sqlite` file name | After the rename ([[open-source-copia]]) the database name stayed old. | Leave it, or become `copia.sqlite` through a migration? |

## Risks in the code (scan of 2026-12-17)

Points seen by the agents that read the code while the wiki was being set up, not yet fixed. Each one is either a bug or a behavior waiting for the owner's decision. A fixed item is deleted from here and written to [[log]].

| Topic | Why it matters | Where |
| --- | --- | --- |
| Source app is the foreground app at polling time | If the user switched to another app within the 0.4 s polling interval after the copy, a wrong source app name can be written. | `Copia/Clipboard/ClipboardMonitor.swift` |
| Retention is based on `createdAt` | An old but frequently used item is deleted too. Is this deliberate? | `Copia/Storage/ClipRepository.swift` (`prune`) |
| The doc comments of `hash` and `pngData` are mixed up | Violates the documentation rule (minor). | `Copia/Clipboard/PasteboardReader.swift` |

## To research

- That restoring on a new Mac sets up the password and the escrow key on that Mac was not tried with a real keychain ([[backup]]). The owner postponed this test; how to try it: install Copia on a second Mac or in a separate macOS user account and use Settings › Backup › Restore from Backup.
- When restoring, a backup file that iCloud removed from disk (only in the cloud) is first downloaded via `NSFileCoordinator`; this path was not tried ([[backup]]). The owner postponed this test; how to try it: right-click the backup file in Finder › "Remove Download", then restore from that file.

- Deduplication is done only against the latest record ([[storage-and-search]]). If another copy comes in between, the same content becomes a new row. Is this the wanted behavior, or is deduplication across the whole history needed?
- With unlimited history ([[unlimited-history]]), how much do the database and the `blobs/` folder grow over time? How is search speed with thousands of images? Is a size limit or warning needed?
- On Macs without a Secure Enclave the protection of locked items is weaker ([[touch-id-lock]]). Should the user be shown a notice in that case?
- The battery/CPU impact of the 0.4 s polling interval was not measured ([[changecount-polling]]).

## Work for the owner

- Make the distribution, signing and versioning decisions above.
- Confirm or correct the "Next" list on the [[status]] page. The list was derived only from gaps in the repo.
- For the places in the decisions that say "Rejected options: Not recorded.", add what you remember. Especially [[tech-stack]], [[local-only-data]], [[open-source-copia]].
