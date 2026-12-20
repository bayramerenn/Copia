---
purpose: Records the decision to keep all data only on the user's Mac, with no network, accounts or telemetry.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
updated: 2026-12-20
---
# Local-only data

**Decision:** Clipboard history lives in a local SQLite file and the blob folder under `~/Library/Application Support/Copia/`. The app has no network requests, accounts, sync or telemetry. The README states this as a feature: "No network, no accounts, no telemetry."

**Why:**
- The clipboard carries the most sensitive content, such as passwords and personal data. Nothing leaving the Mac is the foundation of the privacy promise.
- Infrastructure stays simple: no server, no authentication.

**Consequences:**
- No live sync across devices.
- As of 2026-12-17 there is an optional exception: if the user sets a backup password, Copia writes a password-encrypted backup file to the iCloud Drive folder ([[encrypted-icloud-backup]]). Copia still doesn't go on the network; macOS syncs the file.
- As of 2026-12-20 there is a second exception: for the update check, Copia downloads only the version list (`appcast.xml`); the automatic check is on by default (about once a day, since 2026-12-20 at the owner's request) and can be turned off in Settings; an update is installed only after the user agrees. Clipboard content is never sent ([[distribution-and-updates]]).

**Rejected options:** Not recorded.

**Related pages:** [[privacy]], [[storage-and-search]], [[blob-store]], [[product]], [[open-questions]], [[encrypted-icloud-backup]], [[distribution-and-updates]]
