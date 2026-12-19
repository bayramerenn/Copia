---
purpose: Records the decision to rename the project from "Paste" to "Copia" and prepare it as open source under the MIT license.
type: decision
status: active
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "README.md", "CONTRIBUTING.md", "commit bfd03cf"]
updated: 2026-12-17
---
# The Copia name and open source

**Decision:** The app was renamed from "Paste" to "Copia". The project was prepared for release as open source under the MIT license: README, CONTRIBUTING, LICENSE and `.gitignore` were added. All code comments and CLAUDE.md were translated to English (see [[english-code-language]]). The leftover "Quit Paste" menu text was fixed.

**Why:**
- "Paste" is the name of a commercial app that does the same job. The README presents Copia as "inspired by Paste". Using the same name would cause confusion and a trademark problem. The commit doesn't state this reason explicitly; it was inferred from the name and the README.
- The open source goal needed a language and docs that contributors can read.

**Leftovers:** The database file is still named `paste.sqlite`. It is not recorded whether it was left deliberately so existing user data wouldn't need migrating (see [[open-questions]]).

**Rejected options:** The "Paste" name was abandoned. Whether other candidate names or licenses other than MIT were considered is not recorded.

**Related pages:** [[product]], [[tech-stack]], [[english-code-language]], [[status]]
