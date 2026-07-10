# Contributing to Copia

Thanks for your interest in contributing!

## Getting started

1. Fork and clone the repository.
2. Open `Copia.xcodeproj` in Xcode 16+ and let SPM resolve the dependencies.
3. Run with ⌘R. Auto-paste requires Accessibility permission (System Settings → Privacy & Security → Accessibility); without it, items are only copied to the clipboard.

## Project layout

- `Copia/App` — app entry point and wiring (`AppDelegate` connects everything).
- `Copia/Clipboard` — pasteboard polling, reading, and paste synthesis.
- `Copia/Storage` — GRDB database, repository, and blob store.
- `Copia/UI` — the floating panel, cards, boards, and settings.
- `Copia/Support` — hotkeys, login item, shared helpers.

See `CLAUDE.md` for a deeper architecture walkthrough.

## Guidelines

- Target macOS 14.0; keep the App Sandbox disabled (required for paste synthesis).
- Add English documentation comments (`///`) to every new or changed type, method, property, and enum case.
- Keep changes focused: one feature or fix per pull request.
- Make sure `xcodebuild -project Copia.xcodeproj -scheme Copia build` succeeds before opening a PR.

## Reporting issues

Please include your macOS version, steps to reproduce, and what you expected to happen. Screenshots or screen recordings of the panel help a lot.
