---
purpose: Records why and how the project's memory is kept in Obsidian with the LLM Wiki layout.
type: decision
status: active
date: 2026-12-17
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-20
---

**Changed later (2026-12-20):** The wiki moved from Turkish to English, file names included; see [[english-only]].

# Decision: LLM Wiki in Obsidian

**Decision:**
- The repo folder is also an Obsidian vault. The wiki is in the `wiki/` folder, following Andrej Karpathy's "LLM Wiki" layout.
- Claude writes and maintains the wiki; the owner reads it and gives direction. The wiki is in Turkish; code, code comments, README and CLAUDE.md stay in English.
- The layout is an adaptation to Copia of a structure that was seen to work for two weeks in another of the owner's projects (Nighttold).

**Layers:**

| Layer | In Copia | Who writes |
| --- | --- | --- |
| Raw sources | Code, `README.md`, `CONTRIBUTING.md`, migrations (`Copia/Storage/Database.swift`) | The ground truth |
| Wiki | `wiki/`: status, log, decisions, topics | Claude |
| Schema | `CLAUDE.md` | Together |

**Operations:**
- **Ingest:** Before each commit, the change is recorded in the wiki. `.githooks/pre-commit` stops the commit if a file outside the wiki changed and `wiki/log.md` and `wiki/status.md` were not added.
- **Query:** When Claude looks for something, it reads the [[index]] page first.
- **Maintenance:** `/wiki-maintenance` scans for contradictions, stale information, orphan pages and broken links.
- **Conflicts:** Copia is developed in parallel in several worktrees; `merge=union` in `.gitattributes` stacks the log entries of two sessions one under the other without hand-merging.

**Why:**
- So that "what did we do, where did we leave off" isn't answered from scratch in every new session.
- So that the reasons for decisions don't get lost in commit messages.
- So that the owner can follow the project in Turkish.

**Rejected options:**
- Keeping the knowledge in Claude's own memory files: they aren't shared across sessions and worktrees, and the owner can't read them.
- Writing the wiki in English: considered because the repo is open source, but the wiki's main reader is the owner.

**Open:** Since the repo is public, the wiki is visible to everyone. No secret information goes into the wiki; still, whether the wiki will stay in the repo is on the [[open-questions]] page.

**Related pages:** [[skills-and-agents]], [[log]], [[status]].
