---
name: daily-check
description: Produces Copia's daily status summary - open worktrees and branches, uncommitted work, build health, inbox, open questions and reminders. Use it when the owner says "daily check", "what's up today" or "where are we", or in the first session of the day.
---

# Daily check

Read-only; changes nothing (except the build, which writes only to `build/` or DerivedData). Give the result to the owner as a short, plain summary in Turkish: first the things that need attention, then the things that are "on track" in a single line.

## What to check

1. **Inbox:** Is there a note in `wiki/inbox.md`? If so, say so first and suggest processing it.
2. **Where are we:** `wiki/status.md` → the first three items of "Next"; `grep "^## \[" wiki/log.md | tail -5`.
3. **Parallel work:** `git worktree list` and `git branch -vv`. Worktrees with uncommitted changes (`git -C <path> status --short`), branches ahead of/behind `main`, branches merged into `main` but not deleted. If there is work in another worktree, only report it; don't touch it.
4. **Remote:** after `git fetch --quiet`, the difference between `main` and `origin/main`. Open PRs: `gh pr list`.
5. **Build:** `xcodebuild -project Copia.xcodeproj -scheme Copia -configuration Debug build -quiet 2>&1 | grep -E "error:|warning:" | sort -u | head -20`. If there are errors, put them first; report the number of warnings.
6. **Open questions:** `wiki/open-questions.md` → the "Waiting for a decision" and "Work for the owner" sections; the two oldest or most urgent items.
7. **Reminders:** Is there a reminder in `wiki/status.md` whose date has come or passed?

If something in the summary needs attention, suggest what can be done in one sentence; don't start fixing it on your own.
