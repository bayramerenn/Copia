# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A native clipboard manager for macOS (a Paste-style app). It runs as a menu bar agent (no Dock icon); the global shortcut ⌘⇧V opens a floating panel. All code comments and documentation are in English.

## Building and Running

Xcode project, no test target. SPM dependencies: GRDB.swift, KeyboardShortcuts, Defaults.

```sh
# Build (Release is used if no scheme is specified)
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build
```

The normal development flow is opening `Copia.xcodeproj` in Xcode and hitting ⌘R. Auto-paste (synthesizing Cmd+V) requires Accessibility permission; for this reason the App Sandbox is disabled (`ENABLE_APP_SANDBOX = NO`) — do not enable it. Deployment target: macOS 14.0.

## Architecture

All components are constructed and wired together in `AppDelegate.applicationDidFinishLaunching` (`Copia/App/AppDelegate.swift`) — there is no DI container. `CopiaApp` (SwiftUI `@main`) only provides the MenuBarExtra and Settings scenes.

Data flow:

1. **ClipboardMonitor** (`Copia/Clipboard/`) — macOS has no clipboard-change notification, so it polls `NSPasteboard.general.changeCount` roughly every 0.4 s. `markOwnChange()` prevents the app's own pasteboard writes from being re-captured; `checkNow()` catches fresh copies right before the panel opens.
2. **PasteboardReader** produces a `ClipItem` from the pasteboard (plain text, RTF, image, file, URL); it skips content that password managers mark as concealed. Large payloads (images/files) are written via **BlobStore** to `~/Library/Application Support/Copia/blobs/`.
3. **ClipRepository / AppDatabase** (`Copia/Storage/`) — GRDB `DatabaseQueue` + FTS5, stored at `~/Library/Application Support/Copia/paste.sqlite`. Schema changes are added as new migrations to `AppDatabase.migrator`; duplicates are deduplicated via `contentHash`.
4. **PanelController** (`Copia/UI/ClipboardPanel.swift`) — hosts the SwiftUI `PanelView` inside an `NSPanel` with the `.nonactivatingPanel` style. The panel never steals focus; the foreground app at open time (`previousApp`) is stored so that **Paster** can restore focus to it and synthesize Cmd+V (CGEvent) when pasting. Without Accessibility permission, an item is only copied to the clipboard.
5. **HotkeyManager** (`Copia/Support/`) — binds the global shortcut to the panel using KeyboardShortcuts; the shortcut is configurable in Settings.
6. **SecureVault / SecuritySession** (`Copia/Security/`) — locked items are encrypted (ECDH P-256 + AES-GCM) with a public key, so locking never prompts; the private key lives in the Secure Enclave behind `.userPresence`, so decrypting needs Touch ID. `SecuritySession` holds the authenticated `LAContext` for a configurable window and relocks on screen lock/sleep. A locked item's plaintext columns are cleared (so it drops out of FTS) and its blob is replaced by a `.sealed` file.

Most types are `@MainActor`; storage types such as `ClipRepository`, `BlobStore`, and `PasteboardReader` are `nonisolated`/`Sendable`.

## Documentation Rule

Add an English documentation comment (`///`) to every code element you add or modify: every type (class, struct, enum, protocol, extension), every method and function, every initializer/constructor, every property and field, and every enum case. Docs must explain what the element does, its parameters (`- Parameter`), its return value (`- Returns`), and any errors it throws (`- Throws`). All comments in the codebase — documentation and inline — are in English.
