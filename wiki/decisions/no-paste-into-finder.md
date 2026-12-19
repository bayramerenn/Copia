---
purpose: Records the decision not to send a synthetic ⌘V when the target app is Finder.
type: decision
status: active
date: 2026-12-16
sources: ["[[CLAUDE|CLAUDE.md]]", "commit 829be9c"]
updated: 2026-12-17
---
# No automatic pasting into Finder

**Decision:** If the target app is Finder, `Copia/Clipboard/Paster.swift` only copies the item to the clipboard and does not produce ⌘V.

**Why:**
- Finder turns a text paste into a file named "Pasted …" in the open folder. A note in the code says "which is never what the user meant".

**Rejected options:** Not recorded. (Unknown whether offering it to the user as a setting was considered.)

**Related pages:** [[panel-and-pasting]], [[non-activating-panel]], [[touch-id-lock]]
