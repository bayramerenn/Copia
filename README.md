<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Copia app icon">
</p>

<h1 align="center">Copia</h1>

<p align="center">
  A free, open-source clipboard manager for macOS. Everything you copy, one shortcut away.<br>
  <a href="https://github.com/bayramerenn/Copia-releases/releases/latest"><b>Download the latest version</b></a> · macOS 14 or later
</p>

A native clipboard manager for macOS, inspired by Paste. Copia runs as a menu bar agent (no Dock icon) and shows your clipboard history in a floating panel with a global shortcut.

![The Copia panel with image, link, Touch ID–locked, code and rich text cards, and board tabs](docs/panel-1.1.png)

## Features

- **Automatic capture** — everything you copy (plain text, rich text, images, files, URLs) is captured automatically. No extra keystrokes needed.
- **Floating panel** — press **⌘⇧V** anywhere to open a horizontally scrolling card view of your history. The panel never steals focus from the app you're working in. Older cards load as you scroll, a mouse wheel scrolls the cards sideways, and the header shows how many items (or search results) there are.
- **Paste anywhere** — select an item and press Return (or click it) to paste it directly into the frontmost app.
- **Full-text search** — FTS5-backed prefix search across content and source app, with filter tokens for type, app, and board.
- **Pinboards** — organize items into colored boards via drag & drop; reorder boards by dragging their chips. Items on a board are never pruned.
- **Pinning and titles** — pin important items (⌘P or right-click) so they stay at the front of the list and survive history cleanup; give any card a title (⌘R).
- **Locked items** — lock sensitive items (⌘L) or drop them on a secure board; they are encrypted with a Secure Enclave key, left out of search, and need Touch ID to reveal or paste. An optional Touch ID lock protects the whole panel.
- **Privacy-aware** — content that password managers mark as concealed, transient, or auto-generated is never stored, and you can ignore specific apps entirely. The panel is excluded from screen capture where macOS allows it, and card contents are hidden automatically while the screen is being shared or a remote desktop session (such as AnyDesk) is active.
- **Retention control** — history is kept forever by default; you can limit it to a day, a week, a month, or a year. Pinned items and items on a board are never pruned. Clear History asks first and keeps them too.
- **Encrypted iCloud backup** — optionally back up boards and items (locked ones included) up to every 6 hours to iCloud Drive › Copia Backups, encrypted with a backup password you choose, and restore them on another Mac.
- **Local-only** — everything stays on your Mac in a local SQLite database. No accounts, no telemetry, and nothing you copy ever leaves your Mac. The only network access is the update check, which downloads the list of new versions about once a day (you can turn it off in Settings). The optional backup file is written to your iCloud Drive folder and synced by macOS.
- **Updates** — Copia can update itself; updates are signed and verified before they are installed.

## Installation

1. Download **Copia-x.y.z.zip** from the [latest release](https://github.com/bayramerenn/Copia-releases/releases/latest).
2. Open the zip and drag **Copia.app** into your **Applications** folder.
3. Open Copia. It is signed and notarized by Apple, so it opens without a security warning. Copia lives in the menu bar (no Dock icon); press **⌘⇧V** to open the panel.
4. To paste straight into other apps, allow Copia under **System Settings → Privacy & Security → Accessibility** (see [below](#accessibility-permission-required-for-auto-paste)).

Copia checks for updates about once a day and asks before installing a new version. You can also choose **Check for Updates…** from the menu bar icon's right-click menu, or turn the checks off in Settings.

## Requirements

- macOS 14.0 or later
- Xcode 16+ to build from source (only needed for development)

## Building

1. Open `Copia.xcodeproj` in Xcode.
2. Wait for Swift Package Manager to resolve dependencies ([GRDB.swift](https://github.com/groue/GRDB.swift), [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), [Defaults](https://github.com/sindresorhus/Defaults), [Sparkle](https://github.com/sparkle-project/Sparkle)).
3. Run (⌘R). The app appears as an icon in the menu bar.

Or from the command line:

```sh
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build

# Run the unit tests
xcodebuild -project Copia.xcodeproj -scheme Copia -destination 'platform=macOS' test
```

## Usage

| Action | Shortcut |
| --- | --- |
| Open/close the panel | ⌘⇧V (configurable in Settings) |
| Navigate items | ← / → or Tab / ⇧Tab |
| Paste selected item | Return, or click the card |
| Pin / unpin selected item | ⌘P |
| Edit selected text item | ⌘E |
| Add or edit a card title | ⌘R |
| Lock / unlock selected item (Touch ID) | ⌘L |
| Delete selected item | ⌘⌫ |
| Copy without pasting | configurable in Settings |
| Cycle pinboards | configurable in Settings |
| Close panel / clear search | Esc |
| Open Settings | ⌘, |

Typing while the panel is open searches immediately. A plain ⌫ only edits the search; it never deletes a card.

## Accessibility permission (required for auto-paste)

Pasting into the active app works by synthesizing ⌘V, which requires Accessibility permission: enable Copia under **System Settings → Privacy & Security → Accessibility**. Without it, selecting an item only copies it to the clipboard and you paste manually.

## Data

- Database: `~/Library/Application Support/Copia/paste.sqlite` (GRDB + FTS5)
- Images, rich text, and sealed locked items: `~/Library/Application Support/Copia/blobs/`, with a small JPEG thumbnail next to each image for the panel. Copied files are stored only as paths.
- Backups (optional): iCloud Drive › Copia Backups, as password-encrypted `.copiabackup` files.

## Architecture notes

- The App Sandbox is disabled (`ENABLE_APP_SANDBOX = NO`) — required for global paste synthesis and Accessibility. Do not enable it.
- macOS has no clipboard-change notification, so `NSPasteboard.changeCount` is polled roughly every 0.4 s.
- All components are wired together in `AppDelegate.applicationDidFinishLaunching` — no DI container. See `CLAUDE.md` for a full architecture overview.

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for how to get started.

## License

[MIT](LICENSE)
