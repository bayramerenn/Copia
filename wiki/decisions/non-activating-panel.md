---
purpose: Records the decision that the panel is a non-activating NSPanel and the previous app is stored for pasting.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md"]
updated: 2026-12-17
---
# Non-activating panel

**Decision:** The panel opened with ⌘⇧V is an `NSPanel` with the `.nonactivatingPanel` style (`Copia/UI/ClipboardPanel.swift`). The frontmost app at the moment it opens is stored as `previousApp`. When an item is chosen, `Copia/Clipboard/Paster.swift` brings that app to the front and produces ⌘V.

**Why:**
- The user shouldn't feel pulled away from the app they are typing in. The promise in the README: "The panel never steals focus".
- For the paste to go to the right place, the target app must be known before the panel opens.
- The panel can still take keyboard input (search, arrow keys). For that, the panel can become the key window but doesn't activate the app.

**Exceptions added later:**
- If there is no Accessibility permission, or the target is set to "clipboard" in settings, the item is only copied.
- If the target is Finder, ⌘V is not sent (see [[no-paste-into-finder]]).

**Rejected options:** Not recorded.

**Related pages:** [[panel-and-pasting]], [[sandbox-disabled]], [[settings-and-shortcuts]], [[tech-stack]]
