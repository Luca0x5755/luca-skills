---
name: branch-cleanup
description: 在開 PR 前收斂功能分支反覆修訂的文件與無用交付內容。
disable-model-invocation: true
---

# Branch Cleanup

Prepare one feature branch for its PR. Each writing step saw only its own
change; this skill reads the whole branch as **one change** — the net diff —
and catches what no single step could: debris that repeated revisions left
across commits. Card the evidence, let the user choose, then commit a verified
branch that states the final facts.

## 1. Bound the current branch

Read the current branch name. Run this skill only on a feature branch: stop on
`main`, `dev`, or a detached HEAD. Check `git status` next. An uncommitted
worktree has no settled boundary: stop and ask the user to commit, discard, or
otherwise place those changes before continuing.

Find the branch's start with `git merge-base HEAD main` and
`git merge-base HEAD dev`, for whichever local branches exist. Deduplicate the
commits and choose the one with the fewest commits between it and `HEAD`. If
distinct candidates tie, or no common ancestor exists, ask for a start commit.
Read `git log <start>..HEAD` and `git diff <start>..HEAD`. This scope comes from
local history; upstream tracking and PR metadata are irrelevant.

Then load the document rules this branch's files answer to:

- Load the `/domain-modeling` skill via the Skill tool — mandatory. Its rules
  govern `GLOSSARY.md` and ADRs, including overridden ADRs.
- Read the host's `docs/agents/domain.md` and `CLAUDE.md`: the 現行文件與歷史文件
  section governs every current doc, `GLOSSARY.md` defines 文件快取資訊, and any
  other document rule the host records applies as written.

## 2. Card the branch debris

Read the net diff as if one author wrote it in one sitting, and hold every
changed document to the rules loaded in §1. Follow each changed document's
indexes, capability links, and references across the repo. Keep the scan about
this branch's feature, not unrelated repository cleanup.

Three debris classes have no owning rule elsewhere; card them here:

- **User stories** — repeated or obsolete story prose and acceptance criteria
  across same-goal stories, including broken cross-references.
- **Dead code** — symbols, files, test helpers, comments, or config this branch
  added that nothing at the tip references. Search the tip for each addition;
  when the host's `CLAUDE.md` records a dead-code command, run it and keep only
  findings inside the net diff.
- **Conflicting final facts** — two documents, or a document and the code,
  stating different final behavior.

Give every candidate its own line in this form:

```
<evidence> → <final fact and source> → <proposed action> → <files and references>
```

Separate document candidates from code and config candidates. Later commit time
alone does not establish a final fact. Use explicit supersession, current
governing documents, and implementation evidence. Where sources conflict
without a clear winner, show the conflicting passages and ask the user to
decide before editing that fact. Route unrelated repository-wide truth drift to
`/audit-truth`, behavior-preserving structural changes to `/refactor`, and
repo-wide document normalization to `/bootstrap-truth`.

Offer numbered items and clear groupings. Wait for the user to select the exact
items or groups and settle any open fact conflicts. Unselected and forwarded
items stay in the session report only.

## 3. Apply the selected closeout

Apply each selected item by the rule that carded it. Condense user stories
while preserving story ID traceability and every testable behavior that
remains in the final design. If a host rule conflicts with a selected action,
show the conflict to the user. Apply each user verdict to every downstream
document it affects.

Group selected work by purpose and verification method. For each group:

1. Make the smallest deletion or consolidation that realizes the selected action.
2. Search for every reference to removed ADRs, story IDs, acceptance-criterion
   numbers, and changed rules. Verify document changes with the repo's document
   checks; verify code changes with affected tests, typecheck, build, or
   reference search as appropriate.
3. On a failed check, report the command, output, and affected files. Repair
   within the selected scope or ask the user to narrow or adjudicate it.
4. **Commit — mandatory, commit only.** Green → commit the group on its own,
   for the files it touched; load the `/git-commit` skill via the Skill tool
   — mandatory.
   Unresolved → leave that group's edits uncommitted and list them in the report.

## 4. Close

No candidates, or no selected candidates: report the start commit, scan scope,
and that no files changed.

After edits, review `git diff <start>` and `git status --short`; inspect any
untracked files separately. Run `git diff --check <start>` and the affected
checks. Report the start commit, selected candidates, final facts retained,
commits created, files changed, verification, unresolved conflicts, and items
left untouched.

In either case, report the next step as **one hop tagged with its trigger**, by
the host in `git remote get-url origin` (host unclear → the 遠端 section of
`docs/agents/issue-tracker.md`): GitHub → `/git-pr`, GitLab → `/git-mr` (branch
ready for PR); either one pushes the branch itself. No remote → no hop; say the
work is committed locally.
