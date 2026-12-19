---
purpose: Records the decision that the Settings window is Copia's own window instead of the SwiftUI Settings scene.
type: decision
status: active
date: 2026-12-17
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-17
---
# Copia's own Settings window

**Decision:** `Copia/Support/SettingsWindow.swift` creates and manages the Settings window. The menu bar menu, the panel's "…" menu, ⌘, in the panel and "Settings…" in the app menu all open this window. Each time it opens, the window comes up in the current desktop space (including the space of full-screen apps) and moves to the front; when it is opened from the panel, the panel closes first.

**Why:**
- SwiftUI's `Settings` scene opens reliably only from inside SwiftUI (`SettingsLink`). Trying to open it from AppKit code with `showSettingsWindow:` either didn't open the window at all or opened it in another desktop space.
- Copia is a menu bar agent ([[menu-bar-agent]]); macOS doesn't bring its windows to the front by itself. When the owner was in a full-screen app, Settings could not be reached at all.
- macOS adds "Settings… ⌘," to the app menu by itself, and ⌘, was caught by it before reaching the panel. The panel now catches ⌘, before the menu, and the menu item opens the same window.

**Rejected options:**
- *Calling `openSettings` from a hidden SwiftUI view:* it may work but is fragile, and it still can't control which desktop space the window opens in.

**Related pages:** [[settings-and-shortcuts]], [[menu-bar-agent]], [[panel-and-pasting]]
