---
name: wiki-maintenance
description: Health check of the Copia wiki. Finds and fixes contradictions, stale information, orphan pages and broken links. Use it when the owner says "wiki maintenance" or at the end of a large piece of work.
---

# Wiki maintenance

The rules are in the "Wiki: the project's memory" section of `CLAUDE.md`. Do the following in order:

1. **Broken links:** Check that every `[[...]]` link in `wiki/` points to an existing file (drop the alias after `|` and the heading after `#`). Do the check from the vault root; raw source links such as `[[README]]`, `[[CLAUDE]]`, `[[CONTRIBUTING]]` are also valid.
2. **Orphan pages:** Find wiki pages that no page links to; link them from `index.md` and from a related page.
3. **Index:** Check that the `index.md` list matches the files in `wiki/topics/` and `wiki/decisions/` one to one.
4. **Frontmatter:** Every page has `purpose`, `type` and `updated`; decisions also have `status` and `date`.
5. **Contradiction with the raw source:** Verify the pages against the code. Examples: do the file paths mentioned on a topic page still exist (`git ls-files`)? Does `storage-and-search` know the latest migration (the `registerMigration` lines)? Is a job listed as "next" in `status.md` already finished in the code? The raw source is the truth; fix the wiki.
6. **Duplication:** If raw detail has been copied into the wiki (column lists, Defaults keys, shortcut tables, commands), delete it and write the source's path instead.
7. **Stale information:** Look at `topic` pages not updated for more than 30 days; is there a commit in the related code since that date (`git log --since=<updated> -- <path>`)?
8. **Open questions:** Is there an item in `open-questions.md` that has since been decided?
9. **Inbox:** Is `inbox.md` empty? If there is an unprocessed note, process it.
10. **Privacy:** The repository is public. Check that the wiki has no keys, passwords, emails, clipboard content or personal data.

When done, add a `## [YYYY-MM-DD] wiki | Maintenance` entry to `log.md`. Then give the owner a short summary in Turkish: what was found, what was fixed, which decisions are waiting for them.
