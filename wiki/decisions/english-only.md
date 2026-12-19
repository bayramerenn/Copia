---
purpose: Records the decision that everything in the repository, the wiki included, is written in English with English file names.
type: decision
status: active
date: 2026-12-20
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-20
---
# English only

**Decision:** The whole repository is in English: code, comments, README, CONTRIBUTING, `CLAUDE.md`, the wiki, the skills and agents under `.claude/`, commit messages and every file and folder name. The wiki folders became `decisions/` and `topics/`, the status page `status.md`, the inbox `inbox.md`, the open questions `open-questions.md`; frontmatter keys and values are English too. Chat with the owner stays in Turkish. Test data that deliberately exercises Turkish characters (in `CopiaTests/`) stays as it is.

**Why:**
- The owner asked that nothing in the project be Turkish, and that everything written from now on use English file names.
- Copia is an open source project; a single language makes the wiki and the agent instructions readable to any contributor.

**Rejected options:**
- Keeping the wiki in Turkish for the owner, as [[wiki-obsidian]] and [[english-code-language]] had decided: the owner chose one language for the whole repository.
- Translating the content but keeping the Turkish file names: names show up in links and paths, so they changed too.

**Related pages:** [[english-code-language]], [[wiki-obsidian]], [[skills-and-agents]], [[index]]
