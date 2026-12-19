---
name: build-and-try
description: Builds and runs Copia and tries a change in the real app - panel, capture, pasting, locked items. Use it before a task is called "done", or when the owner says "try", "run" or "build".
---

# Build and try

## 1. Build

```sh
xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug -derivedDataPath build build -quiet
```

- If there are no errors and no new warnings, continue. If the files you changed have new warnings, fix them.
- Check that every element you changed has an English `///` documentation comment (CLAUDE.md "Documentation Rule"). If you are not sure, run the `doc-audit` agent.

## 2. Before running: mind the real data

- Debug and Release use the same bundle id (`com.bayram.Copia`) and the same data folder (`~/Library/Application Support/Copia/`). **The version you try writes to the owner's real clipboard history.** Before testing deletion, the cleanup period, a migration or locking, ask the owner (in Turkish); if needed, first suggest backing up the folder (if you will take the backup yourself, ask for approval).
- If the owner has a Copia open, ask before quitting it. If two copies poll the clipboard at the same time, each copy may be recorded twice.
- If you added a new migration, tell the owner (in Turkish) that going back to the old version may fail to open the database.

### Isolated test (without touching the real data)

- Use a fixed test identity: `PRODUCT_BUNDLE_IDENTIFIER=com.bayram.CopiaTest`, and start with a fake home folder: `CFFIXED_USER_HOME=<scratchpad>/fakehome`. Don't give each test a new identity; the screen control permission is tied to the identity, and every new identity asks for permission again.
- **Before a test that writes to the clipboard, quit the real Copia** (`/Applications/Copia.app`), and reopen it when the test is done. A Mac has a single clipboard; a real Copia left running records the test copies into the owner's history (on 2026-12-20 two 55 MB test images got in this way, and the owner deleted them by hand).
- The panel is hidden from screen sharing (`sharingType = .none`), so it does not show in screenshots. If you need to see the panel, temporarily set it to `.readOnly` only in the test build and revert the source file immediately.
- Do verifications that don't need the screen without the screen: process state (`sample`), window list (CGWindowList), database (`sqlite3 -readonly`).
- Don't release screen control before a test round is finished; every release asks for a new approval.
- In tests that register a login item (launch at login), the test copy may remain in macOS's Login Items list under the name "Copia"; see [[settings-and-shortcuts]].

## 3. Run

```sh
open build/Build/Products/Debug/Copia.app
```

The app opens in the menu bar and does not show in the Dock.

## 4. Try

For GUI testing use the `computer-use` skill. Checklist (only the lines the change touches):

- **Capture:** Copy text, an image and a file in another app; does it show up first in the panel with ⌘⇧V?
- **Focus:** When the panel opens, is the previous app still in front (the menu bar name must not change)?
- **Pasting:** Does Return paste the item into the previous app? Without Accessibility permission it must only be copied to the clipboard.
- **Search:** Does it filter instantly as you type; do the type/app/board tokens work?
- **Locked item:** Lock with ⌘L (it must not ask for Touch ID), show/paste (it must ask for Touch ID), it must not appear in search.
- **Screen layout:** Is the panel in the right place on multiple screens and above a full-screen app?

Report what you saw to the owner (in Turkish); if a screenshot contains clipboard content, don't carry that content into the chat.

## 5. Record it

Write the result of the test (what was tried, what passed, what was not tried) into the `wiki/log.md` entry before committing, and into `wiki/status.md` if needed.
