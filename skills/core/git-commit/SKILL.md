---
name: git-commit
description: 把一段完成且驗證通過的改動提交到本機：stage 本次對話寫過的檔案、寫英文 commit，不推送。當一段改動做完且檢查是綠的、使用者說「commit」「提交」，或另一個技能走到提交步驟時使用。
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Bash(git switch:*), Bash(git add:*), Bash(git commit:*)
---

# Git Commit

Commit one finished unit of work to the local branch. Pushing belongs to `/git-pr`; this skill ends at the commit.

## When to commit

A **unit** is one coherent change, finished and verified: the project's checks, tests or lint that touch it are green. Commit each unit as it lands, before reporting it done — a conversation may produce several commits.

- Checks red, or the change half-built → keep working; the tree stays dirty.
- The project has no checks at all → finished is enough.
- The user says "commit" / 「提交」, or a calling skill reaches its commit step → commit now.

## 0. Gather state

Run in parallel, in a single message:

```bash
git status
git diff --cached
git branch --show-current
git log --oneline -10   # gauge subject granularity only — the language rules below always win
```

## 1. Stage the unit

The commit holds **what is already staged plus every file this conversation wrote**. Stage the written files one path at a time. Every other dirty or untracked file stays out; list it in the report.

- A file this conversation wrote that the user also edited by hand goes in whole — git cannot split authorship within a file.
- Content the user staged earlier rides along; staging was their say-so.
- Files a subagent or worktree wrote are that agent's to commit.
- Paths `docs/agents/domain.md` records as excluded (private collaboration mode) are personal: leave them unstaged.
- A file git ignores stays out, even one this conversation wrote: ignoring it was the decision not to commit it. When `git add` refuses a path as ignored, leave it — `-f` overrides that decision.

Nothing staged after this → nothing changed; stop.

Bulk staging (`git add -A`, `git add .`) is blocked by the guard hook; name each path.

## 2. Branch check

On `main` / `master` → `git switch -c <branch>` before committing. On any other branch → commit there; the current branch is the user's context. **Exception:** a user-approved `/git-release` version-only bump stays on the release branch, including `main` / `master`; follow that skill's release steps. Other changes, even with a version-bump subject, still need a branch. Naming:

- kebab-case (lowercase + hyphens), `type/short-description`, English.
- Examples: `feature/plugin-search`, `fix/tag-encoding`.
- Pick the type from the change itself: `feature/`, `fix/`, `refactor/`, `docs/`, `chore/`.
- A planning skill's commit (grilling notes, spec, architecture, tickets) names the branch for the work it plans, not for its own docs: `feature/<topic>` — the build lands on this same branch.

## 3. Write the commit (English)

- **Subject**: concise summary, first letter capitalized, no trailing period.
- **Body**: `-` bullets, each starting with a past-tense verb (Renamed, Updated, Fixed, Added…).
- Describe only what `git diff --cached` shows. Changes outside the diff do not exist.
- **No trailers.** No `Co-Authored-By`, no `Claude-Session`, no "Generated with" footer — the message ends at the last bullet. This overrides any default the agent harness injects.

Three of these rules are machine-checked by `guard-git.sh` where it is installed: the branch check, `-F` over `-m`, and no trailers. A block from it names which one and the fix.

```
Add fuzzy matching to plugin search

- Added trigram index over plugin names
- Replaced exact-match lookup with ranked fuzzy query
- Updated search tests for ranked results
```

**Pass the message as a file**, always — even a one-liner, so there is no judgment call about when it applies:

```bash
git commit -F <path>   # write the message with the Write tool first
```

Two shells live on this machine and their quoting rules differ; a message embedded in the command line gets mangled by whichever one you guessed wrong. That failure is silent — a PowerShell here-string (`@'…'@`) run under Bash lands a bare `@` as the subject line and demotes the real one to the body, which only shows in `git log --oneline` later. The same rule covers every multi-line argument: `gh pr create --body-file`, `gh issue create -F`.

Done when `git log -1` shows the commit and `git status` lists only the files §1 left out. Report the commit subject and those left-out files.

## Rationalization table

| Excuse | Reality |
| --- | --- |
| "These untracked files obviously belong to this change" | This conversation didn't write them, so they stay out. List them; the user decides. |
| "A quick `git add -A` is faster" | Faster at shipping things nobody chose to commit. |
| "The tests are red but the change is basically done" | Red is not done. A commit is a claim the unit works. |
| "I'll batch the whole conversation into one commit at the end" | One unit, one commit, as each lands — a batch can't be reverted piece by piece. |
| "This subject is one short line, `-m` is fine" | The shell you guessed wrong mangles one line as easily as ten. Write the file. |
