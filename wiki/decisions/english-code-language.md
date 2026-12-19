---
purpose: Records the rule that all comments and docs in the code are in English and every element gets a /// doc comment.
type: decision
status: superseded
date: 2026-07-11
sources: ["[[CLAUDE|CLAUDE.md]]", "CONTRIBUTING.md", "commit bfd03cf"]
updated: 2026-12-20
---
**Superseded (2026-12-20):** The wiki is now in English too; see [[english-only]].

# Code language is English, every element gets a doc comment

**Decision:** All comments in the code (doc and inline) and the project docs (README, CONTRIBUTING, CLAUDE.md) are in English. A `///` doc comment is required for every type, method, property and enum case that is added or changed. Parameters, return values and thrown errors are written too.

**Why:**
- The first code was written with Turkish comments. It was translated to English while preparing for open source (see [[open-source-copia]]), so that foreign contributors can read the code.
- The reason for the doc comment rule is not written down. Since there is no test target, it may serve to keep intent next to the code, but that is an inference.

**Note:** This wiki is deliberately in Turkish. The owner reads Turkish. The code and the English docs inside the repo are not affected by this rule (see [[wiki-obsidian]]).

**Rejected options:** Continuing with Turkish comments was abandoned.

**Related pages:** [[skills-and-agents]], [[wiki-obsidian]], [[open-source-copia]]
