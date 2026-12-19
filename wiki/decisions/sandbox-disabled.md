---
purpose: Records why the App Sandbox is off and why it must not be turned on.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "CONTRIBUTING.md"]
updated: 2026-12-17
---
# App Sandbox is off

**Decision:** `ENABLE_APP_SANDBOX = NO` in the Xcode project. CLAUDE.md, README and CONTRIBUTING all give the same warning: don't turn it on.

**Why:**
- Auto-paste works by sending a synthetic ⌘V (CGEvent) to the frontmost app. That needs Accessibility permission. Sending events to another app is not possible inside the sandbox.
- If there is no Accessibility permission, the app doesn't crash, it only copies. The user pastes by hand.

**Consequences:**
- Mac App Store distribution is practically closed with this setup (the App Store requires the sandbox). The distribution channel has not been decided yet (see [[open-questions]]).
- Hardened Runtime and notarization settings are not visible in the project.

**Rejected options:** Keeping the sandbox on and settling for only "copy to clipboard". That would break the product's main promise (pasting directly anywhere). There is no record of an open discussion; the reasoning was inferred from the docs.

**Related pages:** [[panel-and-pasting]], [[non-activating-panel]], [[privacy]], [[tech-stack]]
