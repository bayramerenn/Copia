---
purpose: Explains what the skills and agents written for recurring work are for and when to use them.
type: topic
sources: ["[[CLAUDE|CLAUDE.md]]"]
updated: 2026-12-17
---

# Skills and agents

**What it is:** Frequently repeated jobs are written down under `.claude/skills/` (skill) and `.claude/agents/` (agent) so that their steps and lessons are not forgotten. A skill is the instruction Claude follows while doing a job; an agent is a helper that works separately and reports the result. You can also call one by its name (example: `/daily-check`).

**Why (2026-12-17):** When the wiki setup was built, the skill and agent structure that worked in Nighttold was adapted to Copia. Copia has no server, no store and no tester; so instead of the release skills there, Copia's own risks were written: not damaging the real clipboard history, locked items not leaking, and the documentation rule.

| Name | Type | When |
| --- | --- | --- |
| `daily-check` | skill | In the first session of the day: inbox, where we are, open worktrees and branches, build, open questions. Read-only. |
| `build-and-try` | skill | Before a job is called "done": build it and try it in the real app. |
| `add-migration` | skill | Adding a column, table or FTS change to the database schema. |
| `wiki-maintenance` | skill | Scan the wiki for contradictions, stale information, orphan pages and broken links. |
| `doc-audit` | agent | Before a commit/PR: the English `///` comment rule in changed Swift code. Read-only. |
| `privacy-audit` | agent | Privacy invariants for work touching capture, storage, locking or a new library. Read-only. |

**Two setups that are not skills:**
- `.githooks/pre-commit`: if a file outside the wiki changed and `wiki/log.md` and `wiki/status.md` were not added to the commit, the commit stops (`status.md` has also been checked since 2026-12-17). The hook does not check topic and decision pages. `git config core.hooksPath .githooks` is needed once in every new clone.
- `wiki/log.md merge=union` in `.gitattributes`: when parallel worktrees write to the log at the same time, git puts both entries one under the other.

**Principles:**
- Every step touching the owner's real clipboard history (deleting, cleanup, trying a migration, closing a running Copia) waits for approval; skills do not replace approval.
- Clipboard content, keys and personal data are not written to skill output or the wiki. The repository is public.
- If a step a skill describes turns out wrong, the skill is fixed; the same mistake does not happen a second time.

**Related pages:** [[wiki-obsidian]], [[privacy]], [[locked-items]], [[storage-and-search]].
