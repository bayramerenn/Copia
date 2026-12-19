---
purpose: Summarizes what is known and the measures taken so that Copia content is not visible to the other side in remote desktop sessions like AnyDesk.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-20
---

# Remote desktop and screen sharing

## The problem

A person connecting to the owner with AnyDesk could see the cards when the owner opened the Copia panel (2026-12-19, the owner tested it). Since Copia holds passwords and connection details, this is a serious leak.

## What is known (research of 2026-12-19)

- Apple: there is no public API to block screen capture; there is also no API that announces screen sharing.
- `NSWindow.sharingType = .none` hides the window in some capture paths and not in others. In a test on the owner's Mac (macOS 27.2.1), ScreenCaptureKit, the screenshot paths and the `screencapture` panel could not see it; `CGDisplayStream`, which gives a continuous stream, did. Reports on the web that "it has not worked since macOS 15" do not fully match this result; the behavior varies by version and capture setup.
- AnyDesk 9.8.2: with `.none` the panel was not visible to the other side (the owner tested it). RustDesk uses `CGDisplayStream` in its open source code, so it most likely does not see it. TeamViewer, Chrome Remote Desktop and macOS Screen Sharing were not tried.
- Noticing the connection is possible (verified with a live session on the owner's Mac): AnyDesk starts a separate `AnyDesk --backend` process for each incoming session; it appears as soon as the request arrives and closes when the session ends. Also SkyLight's private `SLSIsScreenWatcherPresent` function becomes `true` a few seconds after the connection is accepted and returns to `false` when it ends; this marker is not specific to AnyDesk, it is expected to turn on for any tool watching the screen.
- The AnyDesk session also transfers the clipboard to the other side. Even if the panel is hidden, a password copied during the session can go across; the owner was advised to turn off clipboard sharing in AnyDesk.
- Most password and clipboard managers do nothing about this; there are few documented examples of capture protection on macOS (KeePassXC).

The detailed research report is kept outside the repository, on the owner's Mac.

## Measures

1. The panel opens with `sharingType = .none` (`Copia/UI/ClipboardPanel.swift`). Cheap but not guaranteed.
2. **Hidden view** (`Copia/Security/ScreenShareMonitor.swift`): once a second, the screen-watcher marker and the AnyDesk `--backend` process are checked. If either is on, the cards' content is replaced with the text "Hidden"; the title, kind and source app stay visible, file names and character counts are hidden, and the editor does not open. If both are off for two checks in a row, the content comes back. There is no manual toggle: the owner did not want the eye button that was added, and it was removed (2026-12-19). This layer also hides the content in tools where `.none` does not work. The owner tested it live in an AnyDesk session, no problem came up (2026-12-20).
   - Tried (2026-12-19): when a screen recording (`screencapture -v`) started, the hidden view turned on by itself, and turned off when it ended. Single-frame screenshots do not turn on the marker.
   - Card titles are not hidden; no secret information should be written in a title.
   - Not yet there: warning before writing a locked card to the clipboard during a session (AnyDesk transfers the clipboard to the other side).

**Related pages:** [[privacy]], [[locked-items]], [[panel-and-pasting]]
