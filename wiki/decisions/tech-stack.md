---
purpose: Records which language, UI framework and libraries Copia is written with and why they were chosen.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "commit bfd03cf"]
updated: 2026-12-17
---
# Tech stack

**Decision:** The app is written in Swift as a native macOS app. The UI is a mix of AppKit and SwiftUI: the panel is an `NSPanel` (AppKit), the views inside it are SwiftUI. Dependencies are only three packages brought in with SPM: GRDB.swift (SQLite + FTS5), KeyboardShortcuts (global shortcut), Defaults (settings). Target version is macOS 14.0. There is no DI container; everything is wired together in `Copia/App/AppDelegate.swift`.

**Why:**
- A clipboard manager works tightly with the system (pasteboard, CGEvent, Accessibility, Secure Enclave). These are easiest to use with native APIs.
- The non-activating panel is an AppKit feature SwiftUI can't provide on its own. That's why the mixed structure was chosen (see [[non-activating-panel]]).
- GRDB provides migration and FTS5 support out of the box (see [[fts5-search]]).
- The project started on 2026-07-09 from an empty Xcode SwiftUI template. The real code first entered history on 2026-07-11, with the [[open-source-copia]] commit. The writing process in between is not in git.

**Rejected options:** Not recorded. (Unknown whether options such as Electron, Catalyst or Core Data were considered.)

**Related pages:** [[architecture]], [[storage-and-search]], [[settings-and-shortcuts]], [[sandbox-disabled]], [[menu-bar-agent]]
