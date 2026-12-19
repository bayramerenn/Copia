---
purpose: Records the decision to catch clipboard changes by polling every 0.4 seconds instead of a notification.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
updated: 2026-12-17
---
# changeCount polling (0.4 s)

**Decision:** `Copia/Clipboard/ClipboardMonitor.swift` checks `NSPasteboard.general.changeCount` about every 0.4 seconds. If the value changed, the new content is read.

**Why:**
- macOS has no notification that announces a clipboard change. All Paste-like apps work this way.
- 0.4 s is a balance between capture delay and CPU use. It is not recorded whether the value is based on measurement.

**Side decisions:**
- `markOwnChange()` exists so the app's own writes are not captured again.
- `checkNow()` is called right before the panel opens so a fresh copy that falls between two polls is not lost.

**Rejected options:** Not recorded. (Unknown whether a shorter/longer interval or an adaptive interval was tried.)

**Related pages:** [[clipboard-capture]], [[architecture]], [[privacy]]
