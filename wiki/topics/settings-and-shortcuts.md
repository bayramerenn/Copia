---
purpose: Summarizes where user settings are stored, how global shortcuts are bound and what the Settings screens manage.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-21
---

# Settings and shortcuts

## Where settings are stored

All preferences are defined in `Copia/Support/AppSettings.swift` as keys of the `Defaults` library (backed by `UserDefaults`). The keys fall into three groups:

- **General:** launch at login, show in the menu bar, paste target (frontmost app / clipboard only), always plain text, sound, history retention period.
- **Security:** Touch ID for the panel, how long an unlock stays open, clearing the clipboard after a locked item is pasted ([[locked-items]]).
- **Privacy:** skip concealed content, ignored apps ([[privacy]]).

Settings take effect the moment they are read; in most places the value is read with `Defaults[...]` at the time of the action and is not cached.

Important defaults and why:

- Retention is **unlimited**: nothing is deleted automatically unless the user picks a short period. Pinned items and board items are protected from cleanup ([[storage-and-search]]).
- Launch at login: chosen in the welcome window on first launch (since 2026-12-21; from 2026-12-20 it was an alert, before that it was on without asking). At launch `LoginItemManager` applies the value to the system.
- Privacy keys are defined `nonisolated` because `PasteboardReader` reads them off the main thread. If you use a new key in the reader, do the same.

## Global shortcuts

`Copia/Support/HotkeyManager.swift` defines four named shortcuts with the KeyboardShortcuts library and binds them to actions in `AppDelegate`: toggle the panel (default ⌘⇧V), next/previous board, copy the selected item without pasting. All shortcuts can be changed in Settings and fire on key-up.

**Rule:** "Copy selected" defaults to ⌘C. So that the system's normal copy is not broken, it is active only while the panel is open: it is turned off at launch, `PanelController` turns it on when showing the panel and off again when hiding it. A change that breaks this balance breaks ⌘C system-wide. When a shortcut is reset or re-recorded in Settings, the library immediately binds it system-wide; for that reason Settings turns the shortcut off again after those two operations (2026-12-20).

Navigation inside the panel and keys like ⌘P, ⌘E, ⌘L are not global; the panel itself catches them ([[panel-and-pasting]]).

## Launch at login

`Copia/Support/LoginItemManager.swift` adds or removes the app as a login item with `SMAppService.mainApp`. On error it only writes a log. A warning when running from Xcode is normal.

On first launch the welcome window (`Copia/UI/WelcomeWindow.swift`) shows an "Open at login" switch, on by default; it replaced the "Open Copia at login?" alert on 2026-12-21. Installs that already answered the old question do not see the window (it can be opened from the menu bar icon, "Welcome…"). The owner's decision: adding to login items without asking bothers some users, but if the clipboard manager is not running, copies are lost; asking was chosen as the middle ground. The question is not asked if the setting was already changed in Settings or if the login item is already registered (old installs).

- Pitfall: because the Defaults library registers default values, `UserDefaults.object(forKey:)` never returns `nil`; to find out "did the user change it", only the app's own persisted field is checked.
- Pitfall: a Copia copy opened with a separate bundle identifier for testing can also register itself as a login item; after the test it must be opened once with `openAtLogin` off to remove the registration. Even when removed, macOS keeps the entry in System Settings > General > Login Items under the name "Copia", and it gets mixed up with the real Copia (such a copy was left in the owner's list on 2026-12-20). So first-launch tests must be built with a different app name (`PRODUCT_NAME`); `sfltool resetbtm` must not be used because it resets the permissions of all apps.

## Menu bar icon

When "Show in Menu Bar" is turned off, the icon is removed. The app can still be reached with ⌘⇧V, the panel's "…" menu or by relaunching the app; the user is never locked out.

## Settings screen

`Copia/UI/SettingsView.swift` is a single window with a sidebar on the left: **General**, **Privacy**, **Security**, **Backup**, **Shortcuts**.

The window is opened by `Copia/Support/SettingsWindow.swift`, not by SwiftUI's `Settings` scene; every time it opens it comes to the current desktop space and to the front. In the panel, ⌘, closes the panel and opens Settings. Decision: [[own-settings-window]].

- General: shows the state of the Accessibility permission and offers deleting history (including pinned items if wanted). After a delete, the open panel is refreshed with the `clipHistoryChanged` notification.
- Security: turning Touch ID lock on is free, **turning it off asks for Touch ID**; this way the lock cannot be removed easily on a Mac left unlocked.
- Backup: backup password, "Back Up Now", "Show in Finder", "Restore from Backup…". Changing/removing the password asks for Touch ID ([[backup]]).
- Shortcuts: a recorder field and a reset-to-default button for each action.
- Because the Settings window lives outside `AppDelegate`, it reaches the repository through `AppEnvironment.shared`.

**Related pages:** [[backup]] · [[own-settings-window]] · [[architecture]] · [[panel-and-pasting]] · [[privacy]] · [[locked-items]] · [[storage-and-search]] · [[tech-stack]]
