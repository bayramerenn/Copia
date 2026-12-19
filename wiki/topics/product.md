---
purpose: Describes what Copia is, who it is for and which principles it does not compromise on.
type: topic
sources: ["[[README]]", "[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-17
---

# Product

**What it is:** Copia is a native clipboard manager for macOS. It automatically stores everything you copy (text, rich text, image, file, link); you find it again in the floating panel opened with ⌘⇧V and paste it into the app you are working in. It was inspired by the Paste app. It lives in the menu bar, with no Dock icon.

**Who it is for:** Mac users who copy and paste a lot during the day and look again for something they copied in the past. First the owner's own daily tool; open source under the MIT license (see [[open-source-copia]]).

**What will not change (principles):**
- **Everything stays on the Mac.** No network, no account, no telemetry. See [[local-only-data]], [[privacy]].
- **The panel does not steal focus.** Even while it is open, the app you are working in stays in front; pasting goes there. See [[non-activating-panel]].
- **No extra keys.** Copying is enough; capture is automatic. See [[clipboard-capture]].
- **Content that a password manager marks as concealed is never stored.** Sensitive items can be locked and ask for Touch ID. See [[locked-items]].
- **The user's data is not lost.** The default history period is "forever"; items put on boards and pinned items are not deleted by cleanup. See [[unlimited-history]], [[board-items-kept]].

**What exists:** The feature list is in [[README]]; it is not repeated here. Where we are is on the [[status]] page.

**Related pages:** [[architecture]], [[panel-and-pasting]], [[storage-and-search]], [[boards]], [[tech-stack]].
