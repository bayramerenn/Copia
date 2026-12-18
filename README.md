# Copia

A native clipboard manager for macOS, inspired by Paste. Copia runs as a menu bar agent (no Dock icon) and shows your clipboard history in a floating panel with a global shortcut.

![The Copia panel showing image, rich text, and link cards with pinboard tabs](docs/panel.png)

## Features

- **Automatic capture** — everything you copy (plain text, rich text, images, files, URLs) is captured automatically. No extra keystrokes needed.
- **Floating panel** — press **⌘⇧V** anywhere to open a horizontally scrolling card view of your history. The panel never steals focus from the app you're working in.
- **Paste anywhere** — select an item and press Return (or click it) to paste it directly into the frontmost app.
- **Full-text search** — FTS5-backed prefix search across content and source app, with filter tokens for type, app, and board.
- **Pinboards** — organize items into colored boards via drag & drop.
- **Pinning** — pin important items (⌘P or right-click) so they stay at the front of the list and survive history cleanup.
- **Locked items** — lock sensitive items (⌘L) or drop them on a secure board; they are encrypted with a Secure Enclave key, left out of search, and need Touch ID to reveal or paste. An optional Touch ID lock protects the whole panel.
- **Privacy-aware** — content marked as concealed by password managers is never stored, and you can ignore specific apps entirely.
- **Retention control** — keep history for a day, a week, a month, a year, or forever; old items are pruned automatically.
- **Encrypted iCloud backup** — optionally back up boards and items (locked ones included) up to every 6 hours to iCloud Drive › Copia Backups, encrypted with a backup password you choose, and restore them on another Mac.
- **Local-only** — everything stays on your Mac in a local SQLite database. No network, no accounts, no telemetry. The only exception is the optional backup file, which Copia writes to your iCloud Drive folder and macOS syncs.

## Requirements

- macOS 14.0 or later
- Xcode 16+ to build from source

## Building

1. Open `Copia.xcodeproj` in Xcode.
2. Wait for Swift Package Manager to resolve dependencies ([GRDB.swift](https://github.com/groue/GRDB.swift), [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), [Defaults](https://github.com/sindresorhus/Defaults)).
3. Run (⌘R). The app appears as a clipboard icon in the menu bar.

Or from the command line:

```sh
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build
```

## Usage

| Action | Shortcut |
| --- | --- |
| Open/close the panel | ⌘⇧V (configurable in Settings) |
| Navigate items | ← / → or Tab / ⇧Tab |
| Paste selected item | Return, or click the card |
| Pin / unpin selected item | ⌘P |
| Edit selected text item | ⌘E |
| Delete selected item | ⌘⌫ |
| Copy without pasting | configurable in Settings |
| Cycle pinboards | configurable in Settings |
| Close panel / clear search | Esc |

Typing while the panel is open searches immediately.

## Accessibility permission (required for auto-paste)

Pasting into the active app works by synthesizing ⌘V, which requires Accessibility permission: enable Copia under **System Settings → Privacy & Security → Accessibility**. Without it, selecting an item only copies it to the clipboard and you paste manually.

## Data

- Database: `~/Library/Application Support/Copia/paste.sqlite` (GRDB + FTS5)
- Image/file payloads: `~/Library/Application Support/Copia/blobs/`

## Architecture notes

- The App Sandbox is disabled (`ENABLE_APP_SANDBOX = NO`) — required for global paste synthesis and Accessibility. Do not enable it.
- macOS has no clipboard-change notification, so `NSPasteboard.changeCount` is polled roughly every 0.4 s.
- All components are wired together in `AppDelegate.applicationDidFinishLaunching` — no DI container. See `CLAUDE.md` for a full architecture overview.

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for how to get started.

## License

[MIT](LICENSE)
