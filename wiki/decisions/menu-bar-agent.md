---
purpose: Records the decision that the app runs as a menu bar agent with no Dock icon.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit 829be9c"]
updated: 2026-12-20
---
# Menu bar agent

**Decision:** Copia is not visible in the Dock (`LSUIElement = YES`). It lives in the menu bar with a one-color silhouette of the logo (until 2026-12-20 it was the system clipboard icon, see [[app-icon]]). `Copia/App/CopiaApp.swift` only provides the MenuBarExtra and Settings scenes. The real entry point is the global shortcut (⌘⇧V). It launches at login by default.

**Why:**
- A clipboard manager is a helper that runs in the background all the time. It shouldn't take up space in the Dock or show up in the ⌘Tab list.

**Added later (2026-12-16, 829be9c):** If the app is opened again while already running (from Finder or Spotlight), the panel is shown. This keeps the app reachable even if the menu bar icon is hidden.

**Rejected options:** Not recorded.

**Related pages:** [[architecture]], [[settings-and-shortcuts]], [[panel-and-pasting]], [[tech-stack]]
