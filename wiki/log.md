---
purpose: A chronological, append-only record of everything that happens in the project.
type: log
updated: 2026-12-17
---
# Log

Rules:
- A new entry is always added at the bottom.
- Old entries are never edited. If an entry is wrong, a new entry of type `fix` is written below it.
- Heading format: `## [YYYY-MM-DD] type | short title`
- Types: `decision`, `work`, `research`, `test`, `wiki`, `fix`
- Last five entries: `grep "^## \[" wiki/log.md | tail -5`

## [2026-07-09] work | Project started from an empty Xcode template

First commit (fd8f991), an empty SwiftUI Xcode project named "Paste". It contains only the template `ContentView` and the app file. The actual code was never written into the git history. It arrived all at once in the next commit. See [[tech-stack]].

## [2026-07-11] decision | Renamed to Copia, project prepared for open source

bfd03cf renamed the app from "Paste" to "Copia" and added the actual code in one go (about 3,600 added lines): capture, storage, panel, boards, settings. Comments and CLAUDE.md were translated to English. README, CONTRIBUTING, the MIT license and `.gitignore` were added. The core architecture decisions became visible in this commit: [[open-source-copia]], [[english-code-language]], [[sandbox-disabled]], [[changecount-polling]], [[non-activating-panel]], [[local-only-data]], [[fts5-search]], [[blob-store]], [[menu-bar-agent]].

## [2026-07-11] work | Boards became editable

b140162 made boards editable: they can no longer only be deleted, their name and color can be changed too. The new-board form was turned into a shared form that also handles editing. See [[boards]].

## [2026-07-11] work | Panel screenshot added to the README

e5177a1 added a screenshot of the panel (`docs/panel.png`) to the README. 3281d51 replaced the cropped image with an uncropped capture. See [[product]].

## [2026-12-16] fix | Search and blob store bugs fixed

ccfe603 made the board filter apply before the result limit and sorted results so pinned items come first. A LIKE fallback was added for queries FTS5 cannot index (`://`, `@`). Orphaned blob files left behind by consecutive copies are now deleted. TIFF images are converted to PNG on capture. See [[fts5-search]], [[blob-store]].

## [2026-12-16] decision | History is kept forever by default

06649da changed the default retention from one month to "forever", so items are not pruned unless the user asks. The choice of users who had already picked a period is kept. See [[unlimited-history]].

## [2026-12-16] decision | Touch ID locked items, secure boards and app lock

829be9c made sensitive items encryptable with a Secure Enclave key and openable with Touch ID. An item dropped on a secure board locks itself automatically. Opening the panel can optionally require Touch ID. The same commit also brought not sending ⌘V to Finder, showing the panel on reopen, and SQLite `secure_delete`. See [[touch-id-lock]], [[no-paste-into-finder]], [[locked-items]].

## [2026-12-16] decision | Board items are not pruned, cards can have titles

34cd3d2 stopped items on boards from being deleted even when the retention period expires. This is so boards are a permanent archive while history can be short-lived. Cards can be given a searchable title (⌘R). Titles are not encrypted on locked cards either. See [[board-items-kept]], [[boards]].

## [2026-12-17] wiki | Project wiki set up
The LLM Wiki layout that worked in Nighttold was adapted for Copia: `wiki/` (status, log, open questions, inbox, 10 topics, 15 decisions), wiki rules in `CLAUDE.md`, `.githooks/pre-commit` which requires a log entry on commit, `merge=union` for the log, and the Obsidian settings. Copia-specific skills (`daily-check`, `build-and-try`, `add-migration`, `wiki-maintenance`) and two auditor agents (`doc-audit`, `privacy-audit`) were written. The pages were produced by three agents that read the code and git history; the 15 risky points they found are on [[open-questions]]. The sentence in `CLAUDE.md` saying "files are written to the blob store" was fixed: files are stored only as paths. See [[wiki-obsidian]], [[skills-and-agents]].

## [2026-12-17] decision | Commit hook also requires the status page
At the owner's request `.githooks/pre-commit` was tightened: a commit that changes any file outside the wiki must now include both `wiki/log.md` and `wiki/status.md`. Why: checking only the log let the "where are we" page go stale. Topic and decision pages are still kept current by rule, not by the hook. See [[wiki-obsidian]], [[skills-and-agents]].

## [2026-12-17] decision | Encrypted iCloud backup and Copia's own Settings window
The vault key works only on this Mac, so locked cards could not be recovered if the Mac was lost; Copia now backs up boards and cards once a day as a file encrypted with the backup password to iCloud Drive › Copia Backups, and can restore it on another Mac. Backup and restore were tested end to end in two isolated home folders; the owner set the password and the first backup was taken. In the same commit the Settings window moved from a SwiftUI scene to Copia's own window, because it did not open in full-screen spaces and ⌘, did not work. See [[encrypted-icloud-backup]], [[backup]], [[own-settings-window]], [[local-only-data]].

## [2026-12-17] decision | Boards are reordered by dragging
The owner wanted to move board chips by dragging. A `sortOrder` column was added to the `board` table (migration `v5-board-order`, old boards keep their creation order); a chip swaps places when it lands on another chip and the order is saved immediately. Backups carry the order, and old backups without an order field still open. The build is clean; not yet tried in the app. See [[board-ordering]], [[boards]].

## [2026-12-17] decision | Locked cards enter the backup without Touch ID
With a locked card present the automatic backup waited for Touch ID; the owner wanted that removed. When a card is locked its content is also sealed to an escrow key that only the backup password can open (`v5-escrow` migration); the backup carries these copies without opening the cards. A backup was taken without Touch ID in two isolated home folders, password change and restore were tried, and the locked card's content came back correct. The copy has not yet been created in the owner's real data, because an old Copia built by another workspace was running at the time of approval. See [[encrypted-icloud-backup]], [[backup]], [[locked-items]].

## [2026-12-17] decision | Unchanged content is not backed up again
The owner questioned backing up unchanged content every day. With the 7-backup limit, identical backups were deleting different older backups; now a content fingerprint is stored for each backup and if it is the same no file is written. Merely using a card does not count as a change, and locked cards are compared without Touch ID. Six scenarios were tried in an isolated home folder. See [[backup]], [[encrypted-icloud-backup]].

## [2026-12-17] test | Settings shortcut and change check verified by the owner
The owner confirmed on their real setup that ⌘, in the panel opens Settings and that "Back Up Now" takes no backup when nothing changed and says "Already up to date". The restore-to-a-new-Mac test and the restore-from-a-cloud-only-backup test were postponed at the owner's request; noted on [[status]] and [[open-questions]]. See [[backup]], [[own-settings-window]].

## [2026-12-18] fix | Board ordering moved to its own drag gesture
Board chips did not swap on the second drag: SwiftUI reuses the previous drag's data provider, so the dragged board's id went stale. Apple's `reorderable()` API was tried but it was hard to land between two chips. With the owner's approval, ordering was taken out of macOS drag-and-drop and moved to the strip's own gesture tracking (`DragGesture`); the chip follows the cursor and swaps one step once it passes the middle of its neighbor. "Move Left / Move Right" was added to the right-click menu. The owner tested it in the app. See [[board-ordering]], [[boards]].

## [2026-12-18] decision | Backup every 6 hours, old backups thinned out
The owner asked when the backup is taken and saw that information added during the day stayed unbacked until the next day. The automatic backup interval went from 24 hours to 6 hours, checked hourly. A flat limit of 7 backups would have shrunk to two days at this frequency, and 28 backups was too many; now the last 24 hours are kept in full, and before that one backup per day for 7 days. The deletion logic was tried in a separate script with sample file names; the installed version took a backup right away. See [[backup]], [[encrypted-icloud-backup]].

## [2026-12-18] fix | Deletions that lose data were made safe
Once boards began holding permanent information, three deletion paths were found risky (also confirmed by Gemini's review). With the owner's choice, "Clear History…" in the panel now asks for confirmation and deletes only cards that are not pinned and not assigned to a board; the "Keep pinned…" option in Settings also protects board cards; plain ⌫ no longer deletes a card, only ⌘⌫ does. The owner saw the confirmation dialog in the panel. See [[panel-and-pasting]], [[boards]], [[open-questions]].

## [2026-12-18] fix | Board strip widened, card dragging fixed
The owner said the board strip stayed narrow: it was capped at 400 pt, now it grows as wide as the chips and scrolls when there is no room. While fixing the "stale drag id" bug found by Gemini, the first attempt broke a second drag of the same card (SwiftUI does not rerun the start code); the id is now taken from the card under the cursor on mouse down. The "copy far from the cursor" problem the owner complained about was solved by making the copy the same size as the card. Claude tried dragging on screen back to back and with the same card; a test file that landed in the wrong folder during testing was reverted. See [[boards]].

## [2026-12-18] fix | Wrong card on drag and a copy covering the chips
The owner reported that dragging the first card showed the copy far from the cursor, and that the card-sized copy covered the board chips. Claude inspected it on screen: a very wide screenshot overflowed the card and took the clicks of the two cards on its left, so a different card was being dragged (in the owner's try, that card went to "Nighttold"). The card's hit area was limited to its own frame; the drag copy was turned into a transparent canvas showing a small card under the cursor. Tried with two different grab points and a real drop. See [[boards]].

## [2026-12-19] work | Mouse wheel scrolling across cards
The owner said going card by card with the arrow keys through hundreds of cards was slow and chose the mouse wheel from the options. The first version turned the vertical event into a horizontal one; it stayed slow on a plain wheel and did not work at all on the owner's Logitech mouse. A temporary log showed the mouse sends phaseless precise events of about 103 points per click; now the sideways-scrolling area under the cursor is scrolled directly. The owner confirmed with the Logitech mouse. During this, Claude misread a short "broken" notice and once reverted a change that was working. See [[panel-and-pasting]].

## [2026-12-19] fix | Vault key is no longer silently regenerated
A risk also found in Gemini's review: if `vault-public` could not be read, Copia wrote a new key pair over `vault-key` and old locked cards silently became impossible to open. Now the public key is recovered from the private key; if the private key cannot be read, locking fails with an error, and a new pair is generated only when there is no key at all. The real `SecureVault` file was tried in a temporary folder with five scenarios (with the Secure Enclave), all passed. The locking error not being shown to the user was added as a new open question. See [[locked-items]], [[open-questions]].

## [2026-12-19] fix | Locking and unlocking errors now show in the panel
When locking failed the card stayed unlocked but this was only written to the system log; the owner could think a password dropped on a secure board was locked. With the owner's approval, a red warning line that stays for a few seconds was added at the top of the panel: for locking a single card, dropping on a secure board, making a board secure, removing the lock, and locked cards that cannot be opened. It was tried in a fake home folder with the key made unreadable: the warning appeared, the card stayed unlocked, the key file did not change. The warning for a card that cannot be opened needs Touch ID, so it was not tried. See [[locked-items]], [[open-questions]].

## [2026-12-19] work | Load-as-you-scroll and card counter
The panel showed at most 50 cards (found in Gemini's review); more than half of the owner's 116 cards could not be reached by scrolling. With the owner's choice the list loads in pages of 50 as the end approaches; at the owner's request a counter showing the total of the view was added to the top strip. Claude scrolled to the end of the list on screen and saw the oldest cards and the search counter; the owner confirmed the clipboard counter. See [[panel-and-pasting]].

## [2026-12-19] research | Copia privacy on remote desktop
The owner said the person connecting via AnyDesk could see the Copia panel. Research was done in three directions: hiding the window without capturing it, other password and clipboard managers, detecting the session. The panel was given `sharingType = .none`; the owner confirmed in a live AnyDesk session that the panel is no longer visible. In the same session AnyDesk's `--backend` process and SkyLight's screen-watcher flag showed the connection reliably. See [[remote-desktop]], [[privacy]].

## [2026-12-19] work | Card contents are hidden while the screen is shared
Because `sharingType = .none` does not work with every remote desktop tool, a second layer was added with the owner's approval: when the screen-watcher flag or the AnyDesk session process is seen, card contents are hidden and come back when the session ends; they can also be opened manually with an eye button. Claude started a screen recording and tried that it turned on and off by itself, and tried the button on screen. See [[remote-desktop]].

## [2026-12-19] decision | Eye button of the hidden view removed
Claude had added an eye button to the top strip to open the hidden view manually; the owner did not understand its purpose and did not want it, so it was removed. The hidden view turns on only when screen sharing or a remote connection is detected. See [[remote-desktop]].

## [2026-12-19] fix | Image loss when locking and password manager flags
Two bugs left from Gemini's review were fixed. When locking, if the blob file could not be read the error was swallowed and the image was deleted without being sealed; now locking fails with an error and deletes nothing (verified in a fake home folder where the unreadable file raised an error; the panel warning had been tried before; the end-to-end locking screen check was not tried because the screen-control approval did not come). Capture now also skips copies flagged `TransientType` and `AutoGeneratedType`; tried with three flags and two unflagged texts. See [[locked-items]], [[clipboard-capture]], [[open-questions]].

## [2026-12-19] test | Locking errors tried end to end, missing file warning added
At the owner's request the untried parts were tried in a fake home folder and with the owner's Touch ID. A card with an unreadable image file was not locked, the warning appeared, the file stayed in place. When the encrypted file of a locked card was deleted, Copia opened the card with no warning and empty; it now shows the text and gives a "could not fully open" warning. This case had earlier been wrongly counted as fixed and removed from the open questions. See [[locked-items]].

## [2026-12-20] fix | Pasting stops for an unopened locked card
From Gemini's review: `Paster.paste` still sent ⌘V for an unopened locked card without writing anything to the clipboard; only the panel layer protected it. Pasting and copying now reject this case at the very start. The error could not be shown because it does not arise in the panel; the owner confirmed that pasting normal and locked cards was not broken. See [[locked-items]].

## [2026-12-20] fix | Accessibility permission dialog once per launch
When permission was not granted, the system permission dialog opened again on every paste. It is now asked once per launch; later pastes only copy to the clipboard, and the permission can be granted in Settings. It was not tried on screen because it would require revoking the owner's permission. See [[panel-and-pasting]].

## [2026-12-20] decision | Launch at login is asked on first launch
Copia was making itself a login item on first launch without asking. The owner chose the "ask on first launch" option. Two bugs were caught during testing: because of Defaults' registered defaults the setting always looked "changed", and the first faulty try made the test copy a login item; both were fixed, and the test copies' registrations were removed (they may remain as disabled entries in the macOS list). The question appeared on a clean test identity; it did not appear on the owner's install. See [[settings-and-shortcuts]].

## [2026-12-20] fix | Test copy stayed in the login items list
The test copy left over from the first-launch test appeared as a second "Copia" in the owner's Login Items list. The entry is disabled and the file it pointed to was deleted; the only one-command way to make macOS remove the entry would reset the permissions of all apps, so it was not used, and the owner was advised to switch the toggle off. From now on tests like this will be built under a different app name. See [[settings-and-shortcuts]].

## [2026-12-20] fix | Launch failure now shows a warning and quits
A launch error was only logged; Copia looked like it was running but saved nothing. It now shows a warning and quits. Tried in a fake home folder where a file was placed in the data folder's spot; that the app showed the warning and waited was verified from the process state, no screenshot was taken. In this test the owner was bothered by frequent permission prompts: each test copy got a separate identity, so permission was asked again; from now on a single fixed test identity will be used. See [[architecture]].

## [2026-12-20] fix | Freeze when copying a large image fixed
Capture did all the work on the main thread. Reading raw data from the clipboard stayed on the main thread; the summary, PNG conversion and file/database writes were moved to a serial background queue. Tried in a fake home folder with the fixed test identity: text, file, rich text and a 113 MB TIFF were saved in the right order, the TIFF was converted to PNG; the main thread was idle in all samples during processing. A screen check was not requested. See [[clipboard-capture]].

## [2026-12-20] fix | Test copies entered the owner's history
In the background capture test the real Copia was not closed, so test content written to the clipboard (seven cards including two 55 MB images) was saved into the owner's history; the owner deleted it. Isolated testing rules were added to the `build-and-try` skill: the fixed test identity, closing the real Copia before a test that writes to the clipboard, and verification without a screen. See [[skills-and-agents]].

## [2026-12-20] fix | On-disk thumbnails for image scrolling; ⌘C shortcut
The panel decoded the full image on every card, so scrolling stuttered with large screenshots. The owner chose saving to disk from the memory and disk options: a 640-pixel JPEG thumbnail is kept next to each PNG, with a bounded cache in memory. After the privacy audit, the thumbnail of a locked or deleted image is also dropped from memory, locked cards do not produce thumbnails, and half-finished files are cleaned up at launch. Also fixed: ⌘C staying system-wide after the shortcut is reset in Settings. Tried with the fixed test identity; the ⌘C fix was not tried on screen. See [[storage-and-search]], [[settings-and-shortcuts]].

## [2026-12-20] work | README and CONTRIBUTING updated; AnyDesk hidden view tried
The README gained the missing shortcuts (⌘L, ⌘R, ⌘,), the forever-history default, clipboard and pin protection, hiding on screen sharing, thumbnails and the backup location. CONTRIBUTING gained the `Security` and `Backup` folders and the migration, privacy and test rules. The owner tried the automatic hiding of card contents in a remote session with AnyDesk; no problems. See [[remote-desktop]], [[status]].

## [2026-12-20] work | Duplicate files in the icon set removed
Three files in `AppIcon.appiconset` named `icon_32 1.png`, `icon_256 1.png` and `icon_512 1.png` were byte-for-byte identical to the originals, and `Contents.json` pointed to them for the 32, 256 and 512 point 1x sizes. The JSON was redirected to the original files and the copies were deleted; the build produced the icon without trouble. See [[status]].

## [2026-12-20] decision | New app icon
The owner did not want purple, pastel-gradient AI output; after Claude's five color suggestions, they chose the "C" design on a black background made of metal cards that Claude generated in Gemini. Claude cut the gray background with a mask, placed the icon in an 824-pixel body on a 1024 canvas, regenerated the ten sizes and deleted the old " 1" copies; the app was built and the icon in the bundle was checked. See [[app-icon]], [[status]].

## [2026-12-20] work | Menu bar icon turned into the logo
The owner wanted the logo to show in the menu bar too. Since the colored logo is unreadable at 18 pixels, a one-color silhouette was made from the metal cards and added as the `MenuBarIcon` template image; `AppDelegate` now uses it instead of a system symbol. It was run with the test identity and a fake home folder and seen in the menu bar in a screenshot. See [[app-icon]], [[menu-bar-agent]].

## [2026-12-20] decision | Distribution: Developer ID, separate release repo, Sparkle
The owner will get a paid Apple Developer membership, wanted users to be told of a new version automatically, and asked about possibly becoming paid in future. Decision: Developer ID + notarization, `scripts/release.sh` running on the owner's Mac, a separate public `Copia-releases` repo for the zip and appcast (updates keep working even if the code repo is private), and updates through Sparkle. An update-check exception was added to the "never goes on the network" principle; clipboard content is still never sent. See [[distribution-and-updates]], [[distribution]], [[local-only-data]].

## [2026-12-20] work | Unit tests and Sparkle added
The `CopiaTests` target was added (39 tests: migration, record store, search, backup encryption, escrow, thumbnails); during tests the app sets nothing up and files go to a temporary home folder, and it was checked that the real data did not change. The Sparkle package, Hardened Runtime, an update section in Settings and "Check for Updates…" in the menu were added; update checking is off until the signing key is entered. The first release is waiting for the owner's certificate and key setup. See [[distribution]].

## [2026-12-20] work | Release setup and privacy fixes
The privacy audit found no blockers; its suggestions were applied: the script rejects a release without a public key, release notes are written into the appcast (the update window loads no web page), Sparkle's system profile sending is off, and the keychain is neither read nor written during tests. The owner is an individual developer; the script uses Apple's cloud Developer ID certificate. The owner set up the `copia-notary` notarization profile and the Sparkle signing key, and the public key was written into the project. See [[distribution]].

## [2026-12-20] work | First release 1.0.0 published
The public `Copia-releases` repo and GitHub Pages were opened; `scripts/release.sh 1.0.0` built the app, signed it with the cloud Developer ID certificate, Apple notarization accepted it, the zip and appcast were published, and the `v1.0.0` tag was pushed. After a backup was taken, the signed release was installed on the owner's Mac; the owner tried pasting, opening a locked card with Touch ID, and "Check for Updates…", and all three worked. Two old Copia copies showing up in Spotlight were moved to the trash. See [[distribution]], [[distribution-and-updates]].

## [2026-12-20] work | Installation section in the README
The README only explained building from source; the owner could not see how people would install the app. An "Installation" section was added under the features: downloading the latest release from `Copia-releases`, dragging it to Applications, Accessibility permission and automatic updates. See [[distribution]].

## [2026-12-20] decision | The whole repository is now English
The owner asked that nothing in the project stay Turkish and that file names be English from now on. The wiki, the skills and agents under `.claude/`, the pre-commit hook messages and `CLAUDE.md` were translated, and every Turkish file and folder name was renamed with `git mv` (`kararlar/` → `decisions/`, `konular/` → `topics/`, `durum.md` → `status.md`, skills such as `build-and-try`); links and frontmatter keys followed. Test data that exercises Turkish characters stays. See [[english-only]], [[english-code-language]], [[wiki-obsidian]].

## [2026-12-20] work | Editing locked items
The owner noticed that locked cards had no Edit. Locked text, rich text and link cards can now be edited: Touch ID reveals them, the editor works on the in-memory copy, and Save seals the new content at once and renews the escrow copy. A privacy audit found no blocker; its findings were fixed: copies out of the editor are marked concealed, the editor window is hidden from screen sharing and is closed directly when the session locks or sharing starts, Writing Tools are off, and an item locked, unlocked or deleted meanwhile closes the editor without leaving a sealed file behind. `lock` no longer leaves a sealed file when the escrow copy fails. See [[locked-items]].

## [2026-12-20] fix | The panel remembers its place and stays on screen
The panel was put back at the bottom, full width, every time it opened, could be dragged off screen, and could not be made small. It now saves the user's frame after a move or resize (watching the window's move events; Copia's own placement is ignored), pulls it back inside the screen down to the bottom and side edges, and has a smaller minimum (380×260). The default is the owner's chosen frame: full width at the bottom edge, 328 pt tall; Settings has "Reset Panel Position". The first attempt saved the position at the start of a drag and the second stopped above the Dock; both were fixed after the owner tried them. See [[panel-and-pasting]].

## [2026-12-20] test | Locked-item editing tried by the owner
The owner tried editing a locked card with Touch ID on the installed build and confirmed it works. See [[locked-items]].

## [2026-12-20] test | First in-app update: 1.0.0 → 1.1.0
1.1.0 was released with `scripts/release.sh` (notarized, appcast updated, `v1.1.0` tagged). The owner chose "Check for Updates…" and Copia updated itself to 1.1.0 (build 47); Gatekeeper accepts the updated app. Automatic checks were off on this Mac because the Sparkle consent prompt had been answered "no"; Sparkle checks once a day when they are on. See [[distribution]].

## [2026-12-20] decision | Update checks on by default, install only after asking
The owner wanted Copia to find new versions by itself and ask the user before installing. Automatic checks (about once a day) are now the default with no consent prompt, automatic installing stays off so Sparkle's window asks first, and installs that had answered the old prompt with "no" get the checks switched on once. The checks can still be turned off in Settings. See [[distribution-and-updates]], [[local-only-data]].

## [2026-12-21] decision | Release notes in two languages, approved before every release
The owner wanted users to learn what changed, without crowding the update question. Each release now ships English and Turkish notes in `Copia/Resources/WhatsNew.json`, shown once after the update and used as the GitHub release notes; the owner approves them before release, and `release.sh` refuses a version without them (rule added to CLAUDE.md). See [[distribution]].

## [2026-12-21] work | Update card, permission guide and welcome window
Sparkle's windows were replaced by a compact card in the top-right corner (Skip and release notes removed; only progress cards can be hidden). Because the owner's Copia was listed but could not paste (a stale permission entry from an older signature), Copia now explains a missing paste permission on a card, a panel banner, a Settings button and a first-launch welcome window, using the pane name of the running macOS (Apple renamed it in 27.0 and 27.3, research from Paste's help pages and the Apple forums). The welcome window replaced the open-at-login alert. See [[panel-and-pasting]], [[distribution]], [[settings-and-shortcuts]].

## [2026-12-21] work | README header with the new logo and a fresh panel screenshot
The README now opens with the app icon, a one-line description and a download link. The panel screenshot was retaken from a separate test copy filled with invented sample data (image, link, a Touch ID–locked card, code, rich text, three boards), so none of the owner's clipboard history is in it; the temporary capture patch was reverted and the test copy removed. See [[distribution]].

## [2026-12-21] fix | README screenshot renamed to beat image caching
The owner still saw the old screenshot after the push, although GitHub served the new file; the cached copy was keyed by the unchanged name. The file is now `docs/panel-1.1.png`, so browsers and GitHub's image proxy fetch it fresh.
