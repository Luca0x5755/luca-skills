---
name: implement
description: 依規格或一組票建置，在議定的接縫上驅動 TDD，收尾跑一次程式碼審查。
disable-model-invocation: true
---

# Implement

Build one ticket, or one small spec, to a committed state.

**One ticket per context window.** If several tickets are in play, do one and stop. Carrying a finished ticket's context into the next one is how the second one drifts.

## Running commands

Wall-clock time is the budget; a slow command costs the same each time it runs.

- **Capture once.** Send a slow command's output, errors included, to a file, then read or filter the file. A second view of the same run is a `grep` on the file.
- **Scope to the change.** Inside the loop, run the one test or check the change touches. The full suite runs once, in §4.
- **Fan out the independent.** Commands that share no input, output or resource go out as separate tool calls in one message, each with its own output file. Chain with `&&` where a later command needs an earlier one's result. Shared state (`index.lock`, a port, a database, a build directory) means sequence.

## 1. Orient

Given a ticket reference, fetch it through `docs/agents/issue-tracker.md` and state its title before starting; ambiguous reference → ask. Read the ticket and whatever it links. Read `GLOSSARY.md` for vocabulary — names in the code should match the glossary. Read any ADR covering the area; a decision recorded there is settled, not up for reconsideration.

Find the existing pattern before inventing one. Code that reads like the code around it is worth more than code that is locally better and locally unique.

Record `git rev-parse HEAD` before the first change: this ticket's **review point**, the fixed point §5 hands to `/code-review`.

## Escalate

A local issue (本機議題) that turns out not to fit one PR is judged by the criteria at the top of `docs/agents/issue-tracker.md`; they live there only. Such work becomes a remote spec (遠端議題) with a `## 交付段` list, and the flow only runs local to remote — a remote issue never comes back down.

- **Remote recorded, user present:** ask the user once before creating it — an issue on the remote is visible to others. On yes, create the remote spec with the tracker file's command, quoting or citing the local spec (the ticket itself when it has none): this branch's work is 交付段 1, and the unfinished tickets' content folds into later segments. `git rm` the local spec and the remaining tickets in the **same commit** as anything else this run commits, its message carrying segment 1's reference. Two copies edited apart drift, so the remote spec and the deletion land together. Then stop; `/to-tickets` cuts each later segment on its own branch.
- **No user to ask** (an unattended orchestrator): do not create it. Report that the ticket does not fit in one PR and stop.
- **No remote recorded:** escalation has nowhere to go. Tell the user and stop; do not invent a remote.

## 2. Agree the seams

Say, before writing anything: what the public boundary is, what will be tested through it, and what will not be tested at all. Give each proposed seam a one-line note on what it catches and what it misses. A **seam** is where behaviour is observable without reaching inside.

If nothing here has a testable seam, that is the finding — say so and propose one, rather than testing internals to hit a number.

Wait for confirmation on the seams. Everything downstream depends on this being right, and it is cheap to fix now.

## 3. Build

Call the Skill tool with `tdd` — mandatory, before the first test is written, not "if needed". Skipping it silently is the most common way this step fails.

Drive `/tdd` at those seams: one failing test, just enough code, next. Vertical slices, never all the tests up front.

Not every line needs a test first. Wiring, config, and layout do not. The behaviour the ticket is about does.

Between slices: typecheck, and run **that** test file. Not the whole suite — the loop has to stay fast enough to stay in.

## 4. Close and commit

- Full test suite, once. Green.
- Typecheck and lint, clean.
- Re-read the ticket's *Done when* list and check each condition literally.
- The truth layer reflects what this ticket made true: on this branch, so the docs merge with the code, behaviour rules land only in the owning `docs/capabilities/<name>.md`, in the shape recorded in `docs/agents/domain.md`. Update only what this ticket changed — contracts `/to-architecture` or `/frontend-spec` already wrote need no restating. Write each entry of the spec's `## Terms` that this ticket made true into `GLOSSARY.md`, verbatim. A project with no truth layer skips this line, and says so in the report.
- Before writing any current doc in that layer, read the 現行文件與歷史文件 section of the target's `docs/agents/domain.md`; a project without that section skips this line.
- **Close the ticket on the side it lives.** A local issue (本機議題) leaves with the work: `git rm` this ticket's file in the same commit. When no other file in `docs/issues/` cites its spec (grep the spec's file name), or the spec itself was the work, delete the spec too. Before deleting a spec, every promise it issued — frozen ID, `retired` lines included — must already sit in the truth layer, and every `## Terms` entry already sits in `GLOSSARY.md` — missing either, keep the spec and report it; a project with none yet starts its requirements document here. A remote issue (遠端議題) closes by the tracker's own means: the closing reference from `docs/agents/issue-tracker.md` in the PR, or for an acceptance issue the non-closing reference recorded there, left for a person to close. A ticket carrying a `Spec:` line: the commit message carries the remote spec's reference in the form that file's 交付段 section prescribes, so the PR finds it in `git log`.
- Commit to the current branch: load the `/git-commit` skill via the Skill tool — mandatory. Message says what changed and why, and references the ticket. Code, truth layer and ticket removal land in this one commit, so it stands complete before any review.

## 5. Review

Runs after §4's commit, on **committed work only**: whatever else sits in the working tree is the user's, and this step fixes what the review finds.

- Call the Skill tool with `code-review` — mandatory, not optional — passing §1's review point as the fixed point and asking for committed work only, and review against the ticket. Fix what it finds; push back in writing on what you disagree with.
- Fixes made → full suite, typecheck and lint again, green; a fix that changed behaviour updates the truth layer too. Then commit the fixes on top through `/git-commit`.
- No fixes → no commit.
- One review per ticket: the fixes get no second `/code-review`.

## 6. Report

Report: what was built, what the review found, what was left undone and why. **Anything skipped gets said out loud.** A silent omission reads as complete and is the most expensive kind of error to find later.

Always add two lines, `none` when empty: `Tests changed:` — every existing test this ticket edited, deleted or skipped, and why; `Special-cased tests:` — any code path that exists only to satisfy a test's inputs.

Then report the next step as **one hop tagged with its trigger**, the first match. A ticket belongs to this spec when it carries the spec's **citation**: the spec's file name, or for a remote spec the ticket's whole `Spec:` line.

1. The tracker still holds open tickets from this ticket's spec (on a local markdown tracker, grep `docs/issues/` for the citation) → `/implement` (more tickets — `/clear` first).
2. This was the last ticket of a spec cut into more than one → `/branch-cleanup` (multi-ticket spec done): no single session has seen the whole branch. Finished tickets are gone from the tree, so count them in history; two or more paths besides the spec's own file is a match:

   ```bash
   git log <base>..HEAD --no-renames --diff-filter=D -G'<citation>' --name-only --format= -- docs/issues
   ```

   `<base>` is the branch the PR merges into. Tickets that live on the remote are counted there.
3. Anything else, spec or no spec → open the PR, by the host in `git remote get-url origin` (host unclear → the 遠端 section of `docs/agents/issue-tracker.md`): GitHub → `/git-pr`, GitLab → `/git-mr` (branch ready). No remote → no hop; say the work is committed locally.
