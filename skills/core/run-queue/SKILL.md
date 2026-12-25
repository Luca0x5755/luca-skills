---
name: run-queue
description: 已核可的本機票佇列無人看管執行並開 PR；預設串行，可選最多三個工作樹平行建置，卡票擱置，merge 歸使用者。
disable-model-invocation: true
argument-hint: 預設串行；parallel 或 parallel=2 啟用兩個 worker，parallel=3 啟用三個
---

# Run Queue

Drain the local ticket queue to an opened PR. The human gate is the **published spec**: spec and tickets are committed only after the user approves them. The run is unattended after that; merging the PR remains the user's action.

This is the bounded local-queue flow. `/implement-spec` is the separate, steerable whole-spec flow across configured trackers. Local tickets cut from one 交付段 of a remote spec are ordinary queue input; the remote spec itself stays on the tracker. Suggest `/implement-spec` when there are no local tickets; never invoke it automatically. Workers must never invoke either orchestrator.

## 0. Preconditions and mode

- Current branch is a feature branch; working tree clean; every spec and ticket in `docs/issues/` committed. Any miss: report and stop.
- There are local tickets: 本機議題 files in `docs/issues/` with `## Done when` and `## Blocked by` (specs have neither). None → report and stop.
- **Serial is the default**, retaining one fresh implementer context per ticket. An explicit `parallel` or `parallel=2` argument enables at most two implementer workers; `parallel=3` enables at most three. Another limit: report that only 1, 2 or 3 is supported.
- Parallel mode requires background agents, independent branches/worktrees and isolated test resources. If unavailable, report the limitation and use serial execution; do not claim concurrency.
- Read [PARALLEL.md](PARALLEL.md) before creating any worktree or dispatching a parallel worker. It defines preparation, resource admission, integration, denial and cleanup.
- Commands the coordinator itself runs (status, worktree checks, integration verification) follow *Running commands* in `implement/SKILL.md`, read from the parent of this skill's base directory.

The current branch is the **integration branch**, owned by the coordinator. In serial mode it may delegate exclusive checkout ownership to the one worker until that worker stops; no other writer is active. In parallel only the coordinator writes integration. **Done** means the ticket is absent from this branch after its work is integrated and required verification is green. A deletion on a worker branch is only candidate completion.

## 1. Select the frontier

Ready means every `Blocked by` ticket is done on the integration branch and the ticket has no `STALLED` marker. Validate references and cycles against the committed initial graph; a missing dependency with no proof of prior completion is an error, not permission to start.

Choose ready tickets in numeric order. Keep claimed/running ticket IDs, assigned worktrees, retry counts and resource reservations in session memory only; never dispatch an already claimed ticket. No separate persistent progress ledger. After a restart, inspect surviving branches, worktrees and commits before dispatching; an ambiguous active worker is a reason to stop and report.

- Serial: select one ready ticket.
- Parallel: admit up to the requested worker limit of ready, unclaimed tickets whose resources can be isolated per [PARALLEL.md](PARALLEL.md).
- No ready ticket but workers exist: wait for their outcomes; do not open the PR yet.
- No ready ticket and no workers: classify remaining tickets, then §4. An unexplained remainder or graph error stops as an incomplete draft, never as all done.

## 2. Build a ticket

Dispatch a fresh implementer subagent. It reads `implement/SKILL.md` from the parent of this skill's base directory and follows it with these explicit substitutions:

1. Seam confirmation becomes a **reviewer gate**. The worker writes proposed seams in the ticket's `## Notes`; a separate reviewer checks every Done when condition is observable through them. PASS permits tests; FAIL revises the proposal and uses a retry round. No testable seam: `STALLED (no-seam)`.
2. The worker deletes only its own ticket in the candidate commit. **It preserves every spec**, even if its checkout has no remaining reference. The coordinator owns final spec cleanup.
3. The worker commits locally: it loads the `/git-commit` skill via the Skill tool — mandatory; no PR. In parallel it operates only in its assigned worktree and never changes the integration branch.
4. The worker omits `/implement` §5's next-step hop; the coordinator owns what runs next.
5. The worker ends every round, red or green, with a report: check results with any failing output, each Done when condition met or not, and the commit when green. A round stopped at the seam gate reports the gate's verdict instead.

### Bounded retries

One round is one attempt plus verification: `/implement` §4's checks and every Done when condition. Seam revisions and candidate-integration repairs count against the **same per-ticket budget**; the counter does not reset when changing agents or moving to integration. Tickets are not rounds.

Failure signature = failing check name plus first error line.

A worker or seam reviewer that ends with no report, or one missing what item 5 asks for, has failed that round with signature `no-report`. A red round reported honestly keeps its own signature. The next round starts from what the checkout holds: work already committed gets verified, not rebuilt, against the ticket read back with `git show <commit>^:<path>`. If such a ticket ends STALLED, restore its file from there before writing the marker.

- Rounds 1–3: same implementer, with observed failing output.
- At round 4, or immediately when consecutive signatures repeat: a fresh implementer takes over with the ticket, assigned checkout and failing output. The previous worker has stopped before handover.
- Round 5 red, or a repeated signature after handover: STALLED (`round-limit` or `repeat-failure`). No testable seam: `no-seam`.
- A new integration failure after the fifth worker-green round cannot gain a sixth attempt: preserve evidence and mark `round-limit`.

Each round reports what changed and what remains red. An unavailable test environment is reported explicitly; a skipped required test does not count as green.

## 3. Integrate or park

**Serial green:** the worker has committed and removed its ticket on the integration branch after required checks. Release its claim and return to §1.

**Parallel worker green:** follow [PARALLEL.md](PARALLEL.md)'s candidate integration gate. Only coordinator-confirmed integration green releases downstream dependencies and counts as done.

**STALLED:** preserve failing output and any committed candidate work. `git reset --hard HEAD` is limited to the failed ticket's assigned checkout, with no other active writer there; it clears uncommitted changes only. Delete only this ticket's known untracked paths after verifying their absolute paths lie inside that checkout. Never reset the integration branch to erase a committed bad merge.

The coordinator writes the marker on the still-present ticket in the integration branch:

```markdown
STALLED (<rule>): <what was built · which check is red · why the loop stopped>
```

Rules: `round-limit`, `repeat-failure`, `no-seam`, `denied`. Record the observed stop rule, not a speculative diagnosis. Commit only this change: load the `/git-commit` skill via the Skill tool — mandatory. Direct and transitive dependents remain **parked**; other ready tickets may continue unless the stop is systemic.

## 4. Close the queue and open the PR

All workers have stopped, and either no ready ticket remains or a systemic denial stopped dispatch. After denial, still-ready tickets are unrun, not completed. Classify every remaining ticket as STALLED, parked, unrun, or unresolved graph error; preserve its spec while it has any remaining reference.

**Review the branch** — call the Skill tool with `code-review` — mandatory — once over the whole branch, fixed point `git merge-base HEAD <PR base>`, stalled tickets or not; a branch with no diff has nothing to review. After a systemic denial the review still runs, read-only, and its findings go under 未驗證 unrepaired.

- Send the findings you accept to one repair subagent. A fix that changes behaviour updates the truth layer too. It commits each fix once the checks are green: load the `/git-commit` skill via the Skill tool — mandatory. A fix it cannot get green, it reverts by restoring the paths it edited.
- When it ends, check `git status`: edits it left behind are restored the same way, and with no report every finding it has no commit for counts as open.
- Every finding you turn down becomes a `Rejected review finding: <finding> — <why>` bullet for the PR body. This is disclosed self-approval, not a hidden exception.
- Repairs get no second review. An accepted finding still open, or a check still red, makes the PR a draft and is named under 未驗證.

Only now may the coordinator remove an unreferenced spec: verify on the integration branch that every frozen promise ID and retired line is in the truth layer and every `## Terms` entry already sits in `GLOSSARY.md`. Missing either: retain the spec and report incomplete. Commit final cleanup, then run required final integration checks. New failures get focused validation within the affected ticket's remaining budget; unresolved failures remain disclosed, not green.

Tickets carrying a `Spec:` line: the PR body references that remote spec in the form the 交付段 section of `docs/agents/issue-tracker.md` prescribes.

Follow sibling `git-pr/SKILL.md` §A by reading it. Skip `/branch-cleanup`: it needs the user to select items, and the queue runs unattended. Remaining tickets/specs, unresolved findings or unresolved validation: draft PR; none: normal PR. A branch with no deliverable diff cannot open a PR; report that exception and the stalled queue instead of inventing a URL.

Under 測試, disclose **自我核准痕跡**:

- Per completed ticket, and for the repair commits, modified/deleted existing tests: `git show --name-status --diff-filter=MD <commit>`, restricted to test files.
- The `Rejected review finding:` bullets from the branch review.
- Neither: explicitly `none`.

Under 未驗證, include all unfinished tickets and their markers, integration failures, skipped required checks and retained candidate branch pointers.

Done when every queue file has been accounted for, no worker remains active, and the PR URL (or the no-diff exception) is reported. An incomplete draft is an incomplete result, not an implemented spec.

## Rails and report

Hooks stay enabled. A permission denial is immediately systemic; a hook block becomes systemic if it persists after one correction: stop new dispatch and integration, tell workers to stop at a safe point, preserve committed candidates, mark the current ticket `STALLED (denied)`, then prepare the incomplete report. Creating/pushing a draft still requires working permissions; if denied, report the local branch instead.

Report per ticket: integrated green, STALLED with rule, parked, or unrun; rounds used; worker and integration evidence; then PR/local-branch pointer. Report permission prompts with their commands and reasons. Say every omission out loud.
