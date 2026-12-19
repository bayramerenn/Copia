# Contributing to Copia

Thanks for your interest in contributing!

## Getting started

1. Fork and clone the repository.
2. Open `Copia.xcodeproj` in Xcode 16+ and let SPM resolve the dependencies.
3. Run with ⌘R. Auto-paste requires Accessibility permission (System Settings → Privacy & Security → Accessibility); without it, items are only copied to the clipboard.

## Project layout

- `Copia/App` — app entry point and wiring (`AppDelegate` connects everything).
- `Copia/Clipboard` — pasteboard polling, reading, and paste synthesis.
- `Copia/Storage` — GRDB database (migrations in `Database.swift`), repository, blob store, and image thumbnails.
- `Copia/Security` — locked items (Secure Enclave encryption, Touch ID session) and screen-sharing detection.
- `Copia/Backup` — password-encrypted iCloud Drive backup and restore, including the escrow copies of locked items.
- `Copia/UI` — the floating panel, cards, boards, and settings.
- `Copia/Support` — hotkeys, login item, in-app updates (Sparkle), shared helpers.
- `CopiaTests` — unit tests (migrations, repository, search, backup crypto, thumbnails).
- `scripts` — the release script (Developer ID signing, notarization, appcast).

See `CLAUDE.md` for a deeper architecture walkthrough.

## Guidelines

- Target macOS 14.0; keep the App Sandbox disabled (required for paste synthesis).
- Add English documentation comments (`///`) to every new or changed type, method, property, and enum case.
- Keep changes focused: one feature or fix per pull request.
- Database schema changes go in a new migration in `AppDatabase.migrator`; never edit an existing one.
- Never store, log, or send clipboard contents anywhere but the local database. The only network access is Sparkle's update check; do not add any other.
- Add or update unit tests in `CopiaTests/` for storage, search, migration and backup changes, and run `xcodebuild -project Copia.xcodeproj -scheme Copia -destination 'platform=macOS' test`. Tests must use in-memory databases and temporary folders, never the real Application Support data. UI changes still need a try in the running app.
- Make sure `xcodebuild -project Copia.xcodeproj -scheme Copia build` succeeds before opening a PR.

## Reporting issues

Please include your macOS version, steps to reproduce, and what you expected to happen. Screenshots or screen recordings of the panel help a lot.
