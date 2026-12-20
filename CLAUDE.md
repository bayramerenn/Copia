# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

A native clipboard manager for macOS (a Paste-style app). It runs as a menu bar agent (no Dock icon); the global shortcut ⌘⇧V opens a floating panel. Everything in the repository is in English: code, comments, documentation (README, CONTRIBUTING, this file), the project wiki under `wiki/`, skills and agents under `.claude/`, commit messages, and every file and folder name. Do not add Turkish text or Turkish file names anywhere. The only exception is test data that deliberately exercises Turkish characters (e.g. in `CopiaTests/`). Chat with the owner in Turkish; what you write into files stays English.

## Building and Running

Xcode project with an app-hosted unit test target (`CopiaTests/`). SPM dependencies: GRDB.swift, KeyboardShortcuts, Defaults, Sparkle.

```sh
# Build (Release is used if no scheme is specified)
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build

# Unit tests (in-memory databases; the scheme points CFFIXED_USER_HOME at a temp folder,
# and AppDelegate sets nothing up in the test host, so real data is never touched)
xcodebuild -project Copia.xcodeproj -scheme Copia -destination 'platform=macOS' test
```

Releases are built, signed with Developer ID, notarized and published by `scripts/release.sh` on the owner's Mac (see `wiki/topics/distribution.md`). In-app updates use Sparkle (`Copia/Support/UpdateController.swift`); the appcast lives in the public `Copia-releases` repository. Update checks stay off in builds without `SPARKLE_PUBLIC_ED_KEY`.

The normal development flow is opening `Copia.xcodeproj` in Xcode and hitting ⌘R. Auto-paste (synthesizing Cmd+V) requires Accessibility permission; for this reason the App Sandbox is disabled (`ENABLE_APP_SANDBOX = NO`) — do not enable it. Deployment target: macOS 14.0.

## Architecture

All components are constructed and wired together in `AppDelegate.applicationDidFinishLaunching` (`Copia/App/AppDelegate.swift`) — there is no DI container. `CopiaApp` (SwiftUI `@main`) only provides the MenuBarExtra and Settings scenes.

Data flow:

1. **ClipboardMonitor** (`Copia/Clipboard/`) — macOS has no clipboard-change notification, so it polls `NSPasteboard.general.changeCount` roughly every 0.4 s. `markOwnChange()` prevents the app's own pasteboard writes from being re-captured; `checkNow()` catches fresh copies right before the panel opens.
2. **PasteboardReader** produces a `ClipItem` from the pasteboard (plain text, RTF, image, file, URL); it skips content that password managers mark as concealed. Large payloads (images, always converted to PNG, and RTF/HTML) are written via **BlobStore** to `~/Library/Application Support/Copia/blobs/`; copied files are stored only as paths, not copied.
3. **ClipRepository / AppDatabase** (`Copia/Storage/`) — GRDB `DatabaseQueue` + FTS5, stored at `~/Library/Application Support/Copia/paste.sqlite`. Schema changes are added as new migrations to `AppDatabase.migrator`; duplicates are deduplicated via `contentHash`.
4. **PanelController** (`Copia/UI/ClipboardPanel.swift`) — hosts the SwiftUI `PanelView` inside an `NSPanel` with the `.nonactivatingPanel` style. The panel never steals focus; the foreground app at open time (`previousApp`) is stored so that **Paster** can restore focus to it and synthesize Cmd+V (CGEvent) when pasting. Without Accessibility permission, an item is only copied to the clipboard.
5. **HotkeyManager** (`Copia/Support/`) — binds the global shortcut to the panel using KeyboardShortcuts; the shortcut is configurable in Settings.
6. **SecureVault / SecuritySession** (`Copia/Security/`) — locked items are encrypted (ECDH P-256 + AES-GCM) with a public key, so locking never prompts; the private key lives in the Secure Enclave behind `.userPresence`, so decrypting needs Touch ID. `SecuritySession` holds the authenticated `LAContext` for a configurable window and relocks on screen lock/sleep. A locked item's plaintext columns are cleared (so it drops out of FTS) and its blob is replaced by a `.sealed` file.
7. **BackupService** (`Copia/Backup/`) — writes a password-encrypted `.copiabackup` file (PBKDF2-HMAC-SHA256 + AES-GCM) to iCloud Drive › Copia Backups and restores it; locked items travel as escrow copies (sealed at lock time to a backup escrow key whose private half is stored only password-wrapped, see `BackupEscrow`), so backups need no Touch ID, and are re-locked on restore. The backup password lives in the login keychain; `AppDelegate` runs the daily auto-backup off the main thread.

Most types are `@MainActor`; storage types such as `ClipRepository`, `BlobStore`, and `PasteboardReader` are `nonisolated`/`Sendable`.

## Releases

Every release ships user-facing "what's new" notes, shown once inside the app after the update (`Copia/Support/WhatsNew.swift`) and used as the release notes:

- Before running `scripts/release.sh <version>`, add the version to `Copia/Resources/WhatsNew.json` with an `en` and a `tr` list: one or two short sentences per change, written for users (what they can now do), not commit subjects or internal details.
- Show the owner both the English and the Turkish text and wait for approval before releasing. The script refuses a version that has no notes in both languages.

## Documentation Rule

Add an English documentation comment (`///`) to every code element you add or modify: every type (class, struct, enum, protocol, extension), every method and function, every initializer/constructor, every property and field, and every enum case. Docs must explain what the element does, its parameters (`- Parameter`), its return value (`- Returns`), and any errors it throws (`- Throws`). All comments in the codebase — documentation and inline — are in English.

## Wiki: the project's memory

The repository is also an Obsidian vault. The project's memory lives in `wiki/` and follows Andrej Karpathy's "LLM Wiki" pattern:

- **Raw sources:** the code, `README.md`, `CONTRIBUTING.md`, the GRDB migrations in `Copia/Storage/Database.swift`. These are the truth.
- **Wiki:** `wiki/`. Summaries of the raw sources, decisions and topic pages. Claude writes and maintains it; the owner reads it.
- **Schema:** this file. Evolved together with the owner.

If the wiki and a raw source disagree, the raw source wins and the wiki is fixed.

**The wiki never repeats the raw source.** Table columns, Defaults keys, shortcut lists, commands and migration contents stay in the code/README only; the same fact in two places goes stale. The wiki keeps what cannot be read from the code: why something was done, which options were rejected, where we left off, which questions are open. Topic pages are short maps: what it is, why it matters, which invariants it follows, where the details are.

The wiki is the project's single memory. Project knowledge goes here, not into Claude's private memory files.

Current state and the wiki map:

@wiki/status.md
@wiki/index.md

### At the start of a session

1. Read `wiki/inbox.md`. If the owner left a note, work it into the relevant pages, delete the processed item and record it in `log.md`.
2. When you need information, find the page via `wiki/index.md` first; go to the raw source if the page is not enough.
3. Recent events: `grep "^## \[" wiki/log.md | tail -5`
4. In the first session of the day, run the `daily-check` skill and give the owner the summary.

Skills and agents for recurring work live under `.claude/`; which one to use when is on `wiki/topics/skills-and-agents.md`.

### Before every commit: feed the wiki

Everything the commit changes is recorded in the wiki before committing:

1. **`wiki/log.md`:** append an entry at the bottom. Format: `## [YYYY-MM-DD] type | short title`. Types: `decision`, `work`, `research`, `test`, `wiki`, `fix`. Then two to four sentences: what happened, why, and `[[links]]` to the related pages. Old entries are never edited.
2. **`wiki/status.md`:** update "Done" and "Next".
3. **Topic pages:** update the page describing the changed behavior (e.g. a capture change → `topics/clipboard-capture.md`).
4. **New decision:** open a page under `wiki/decisions/` and add it to the table in `index.md`. If it replaces an older decision, set the old page's `status` to `superseded` and link to the new one; never delete the old page.
5. **Open questions:** remove answered questions from `open-questions.md`, add new ones.
6. Refresh the `updated` date of every page you touched.

`.githooks/pre-commit` enforces this: if a file outside `wiki/` is staged and `wiki/log.md` or `wiki/status.md` is not, the commit stops. Topic and decision pages are not checked by the hook; keeping them current is still your job. The hook is enabled per clone with `git config core.hooksPath .githooks`. Skip it (`--no-verify`) only when the owner explicitly asks. `.gitattributes` merges `wiki/log.md` with `merge=union`, so parallel worktrees appending to the log never conflict.

### Page rules

- **Language:** English, plain and short. Explain a technical term once when needed.
- **File names:** English, lowercase, words separated by hyphens (`clipboard-capture.md`).
- **Frontmatter:** every page starts with:

  ```yaml
  ---
  purpose: One sentence saying what this page is for.
  type: decision | topic | status | index | log | questions | inbox
  status: active | superseded | cancelled   # decisions only
  date: YYYY-MM-DD                          # decisions only: decision day
  sources: ["[[CLAUDE|CLAUDE.md]]"]         # raw sources this page relies on
  updated: YYYY-MM-DD
  ---
  ```

- **Decision page layout:** Decision, Why, Rejected options, Related pages.
- **Links:** wiki pages link with Obsidian links: `[[clipboard-capture]]`. Raw markdown sources by path: `[[README]]`. Code files are not visible in Obsidian, so their paths are written in backticks: `` `Copia/Clipboard/Paster.swift` ``.
- **No orphans:** every new page is linked from `index.md` and at least one related page.
- **Folders:** only `decisions/` and `topics/`. Ask the owner before adding a folder.
- **Secrets:** no keys, passwords, clipboard contents or personal data in the wiki.

### Wiki maintenance

When the owner asks, or at the end of a large piece of work, run `/wiki-maintenance`: contradictions, stale facts, orphan pages and broken links are checked and fixed.

### Keep valuable answers

If an answer has lasting value (research, comparison, explanation), it must not get lost in the chat: save it as a page under `topics/` and record it in `log.md`.
