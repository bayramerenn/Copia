---
purpose: Shows Copia's parts, how they connect to each other and the path of data from copying to pasting on a single page.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-20
---

# Architecture

Copia is a menu bar agent: it has no icon in the Dock (`INFOPLIST_KEY_LSUIElement = YES`). In the background it watches the clipboard, writes the history to local SQLite, shows it in a panel that opens from the bottom with ⌘⇧V, and pastes the selected item into the previous app.

## Who builds whom

There is no DI container (a framework that sets up dependencies automatically). Everything is built by hand and in order inside `applicationDidFinishLaunching` in `Copia/App/AppDelegate.swift`:

1. Single-instance check: if another Copia with the same bundle id is running, the new one quits.
2. Storage: `AppDatabase` → `ClipRepository`, `BlobStore`, `SecureVault`.
3. Capture: `PasteboardReader` + `ClipboardMonitor`.
4. Pasting and UI: `Paster` → `PanelController` (containing `PanelViewModel` and the SwiftUI `PanelView`).
5. Shortcuts (`HotkeyManager`), the menu bar icon, the login item and a one-time history cleanup at launch.

`Copia/App/CopiaApp.swift` only provides the SwiftUI `Settings` scene (the actual Settings window is opened by `SettingsWindow`, [[own-settings-window]]); the menu bar icon is not SwiftUI but an `NSStatusItem` in `AppDelegate` (left click opens the panel, right click opens a Settings/Quit menu).

The SwiftUI Settings screen cannot reach `AppDelegate`. So `Copia/Support/AppEnvironment.swift` shares the repository and refreshes the open panel with the `clipHistoryChanged` notification.

## Data flow

```
 user ⌘C                 every 0.4 s
 ─────────────► NSPasteboard ◄────────── ClipboardMonitor (polling)
                                              │ PasteboardReader → ClipItem
                                              │ (large data → BlobStore)
                                              ▼
                                        ClipRepository (GRDB + FTS5)
                                              │
 ⌘⇧V ─► HotkeyManager ─► PanelController ◄────┘  list / search
                              │ selection (Return / click)
                              ▼
                           Paster ── write to clipboard + markOwnChange
                              │ previousApp.activate() + Cmd+V (CGEvent)
                              ▼
                        previous app
```

## What must not change

- **The panel does not steal focus.** Pasting working depends on this; details in [[panel-and-pasting]] and [[non-activating-panel]].
- **The clipboard we write ourselves is not captured again.** Every path that writes to the clipboard must call `monitor.markOwnChange()` ([[clipboard-capture]]).
- **The sandbox stays off.** It is needed to produce Cmd+V and for Accessibility permission ([[sandbox-disabled]]).
- **All data stays local.** No network, no account, no telemetry ([[local-only-data]]).
- UI types are mostly `@MainActor`; storage types such as `PasteboardReader`, `ClipRepository`, `BlobStore` are `nonisolated`. The `Defaults` keys that `PasteboardReader` reads are defined `nonisolated` for this reason.

## Caution

- If an error happens at launch (`do/catch`) only a log is written; the app runs but the monitor and panel are not set up. Look here for silent breakage.
- After every new capture `pruneHistory()` runs; so the retention cleanup is done continuously in small steps.
- If the app is launched again while it is already open (`applicationShouldHandleReopen`) the panel opens; this is how the app is reached even when the menu icon is hidden.

## Where things are

| Folder | Contents |
| --- | --- |
| `Copia/App/` | Entry point and wiring |
| `Copia/Clipboard/` | Capture and pasting |
| `Copia/UI/` | Panel, cards, editor, Settings |
| `Copia/Support/` | Setting keys, shortcuts, login item |
| `Copia/Storage/` | Database and blob files |
| `Copia/Security/` | Locked items, Touch ID session |

**Related pages:** [[clipboard-capture]] · [[panel-and-pasting]] · [[settings-and-shortcuts]] · [[storage-and-search]] · [[locked-items]] · [[tech-stack]] · [[product]]

**Launch error (2026-12-20):** If the setup inside `applicationDidFinishLaunching` fails (database, blob store, vault), Copia logs the error, shows a "Copia could not start" alert with the data folder's path and quits. Before, it was only logged; the menu bar icon showed but nothing was saved.
