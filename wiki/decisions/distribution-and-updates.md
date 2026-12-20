---
purpose: Records the decision on how Copia is signed and distributed and how updates reach the user.
type: decision
status: active
date: 2026-12-20
sources: ["[[CLAUDE|CLAUDE.md]]", "[[README]]"]
updated: 2026-12-20
---
# Distribution and updates

**Decision:**
- Copia is distributed signed with a Developer ID and notarized by Apple. The owner is getting a paid Apple Developer Program membership.
- Releases live in a separate, public `Copia-releases` repo: the zip files on that repo's Releases page, the update list (`appcast.xml`) on the same repo's GitHub Pages site. Even if the code repo is private, downloads and updates keep working.
- In-app updates use Sparkle. Updates are signed with Sparkle's EdDSA key; the key lives only in the owner's keychain.
- `scripts/release.sh` on the owner's Mac publishes the release (build, signing, notarization, appcast, GitHub Release, tag). Signing and notarization credentials are not put on GitHub.

**Why:**
- macOS blocks an app that is not notarized on first launch; asking the user to "open anyway" loses trust.
- The owner wanted users to be told about a new version automatically; only in-app updating provides that.
- The app may become paid in the future. If the update address were tied to the code repo, updates would stop once the repo went private. A separate release repo and Pages address protect against that; if a domain is bought later it gets attached to Pages and the old address redirects. Details: [[distribution]].

**Consequences:**
- A second exception to the [[local-only-data]] decision: Copia downloads `appcast.xml` for the update check. No clipboard content, cards or usage information is sent. The automatic check is on by default (about once a day) and can be turned off in Settings; a found update is installed only after the user agrees in Sparkle's window. At first it was opt-in through Sparkle's consent prompt; the owner wanted the app itself to ask when an update exists, so on 2026-12-20 the checks became the default and installs that had said "no" were switched on once.
- No Mac App Store route ([[sandbox-disabled]]).

**Rejected options:**
- GitHub Releases only: users aren't notified.
- Homebrew cask: users learn about updates only through `brew upgrade`; postponed, can be added if wanted.
- Unsigned distribution: rejected because of the Gatekeeper warning.
- Releasing with GitHub Actions: the certificate would have to be put on GitHub; a local script was preferred.
- Updating from the code repo's Releases page: breaks if the repo becomes private.

**Related pages:** [[distribution]], [[local-only-data]], [[open-source-copia]], [[sandbox-disabled]], [[privacy]]
