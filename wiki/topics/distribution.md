---
purpose: Summarizes Copia's release path, the owner's one-time setup tasks and the path to follow if it ever becomes paid.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-21
---
# Distribution

Decision: [[distribution-and-updates]]. Release script: `scripts/release.sh` (the steps are written at the top of the file).

## One-time setup (the owner does this)

Claude does not handle passwords, certificates and keys:
1. Apple Developer Program membership.
2. Xcode must be signed in with the developer account (Settings › Accounts). The owner is an individual developer (Account Holder); the account has a Developer ID certificate managed by Apple in the cloud, the script uses it, and no certificate needs to be installed on the Mac separately. The displayed expiry date of the Developer ID certificates on the account (including cloud ones) is 2027-02-02; before that date, when making a release, check whether it was renewed. Releases signed and notarized with an expired certificate keep working.
3. An app-specific password for notarization and the `copia-notary` profile via `notarytool store-credentials`.
4. The update signing key, made with Sparkle's `generate_keys` tool. The private key stays in the keychain; the public key goes into the app's Info.plist. If the private key is lost, no update can ever be sent to existing installs again, so it must be backed up.
5. The public `Copia-releases` repo, with GitHub Pages enabled.

## Release notes ("what's new")

Every release has user-facing notes in English and Turkish in `Copia/Resources/WhatsNew.json`, approved by the owner before release (rule in CLAUDE.md "Releases"). Copia shows them once after an update, in the user's language, on a card in the top-right corner; they are also the GitHub release notes. `scripts/release.sh` refuses a version without them. The owner chose this over notes on the "Update Available" card, which only says which version is available.

## Update card

Sparkle's standard windows are replaced by one card in the top-right corner (`Copia/Support/UpdateDriver.swift`, `Copia/UI/UpdateCard.swift`): Update Available (Later / Install), Downloading with a progress bar, Preparing, Ready to Install (Later / Restart Now), Installing, Up to Date (only for a check started by hand), Failed. Skip and inline release notes were dropped at the owner's request; only progress cards have a small × that hides them while the work continues.

## What must not change

- The update URL is written into every installed Copia; if it changes later, old installs cannot receive updates. If it is moved, a redirect from the old address must remain.
- The bundle identifier must stay the same; settings, data and keychain entries depend on it.
- The build number must increase with every release; Sparkle compares versions with it. The script uses the commit count.

## When the signature changes

Moving to a Developer ID signature changes the app's signature. macOS may reset the Accessibility permission, and the keychain may ask for permission once. The Secure Enclave key and the vault files are tied to the team identity. On the move to 1.0.0, a locked card was opened with Touch ID on the owner's Mac and pasting worked (2026-12-20). If the signature or team changes again, take a backup first.

## Tests

The `CopiaTests` target tests migrations, the item repository, search, backup encryption and thumbnails. Tests do not touch real data: databases are in memory, files are in a temporary home folder. Locking and Touch ID are not in the tests because they need real hardware and the keychain; they are tried by hand.

## If it becomes paid later

- Releases published under MIT stay MIT; later releases can be closed or paid. For this the owner must be the sole owner of the code; if outside contributions are accepted, a CLA is needed. A specialist should be consulted for the legal part.
- The Mac App Store path is closed ([[sandbox-disabled]]). Sales go through a service that handles tax such as Paddle or Lemon Squeezy, or through Setapp.
- License checking must be offline: the app verifies a signed license key without going to the network. This keeps the [[local-only-data]] principle.
- The update channel stays the same; paid releases also come from the same appcast.

**Related pages:** [[distribution-and-updates]], [[open-source-copia]], [[product]]
