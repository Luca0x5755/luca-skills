# Show the local Blocked by line in the to-tickets template (drift)

## Done when
- In `skills/core/to-tickets/SKILL.md` §Ticket shape, the `## Blocked by` section shows the 本機議題 form: a `Blocked by: <file>` line, or `Blocked by: none`, as written in the tracker file. It no longer offers `"nothing"` as the empty value.
- The 遠端議題 form (`#12, #14`) stays.
- The `## Blocked by` heading stays, because `/run-queue` identifies tickets by it.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a. Verdict 文件對 (the tracker file is right).

- `docs/agents/issue-tracker.md` §本機 「阻塞關係寫在正文：`Blocked by: ISSUE-NNN-<slug>.md`；沒有依賴時寫 `Blocked by: none`」.
- `skills/core/to-tickets/SKILL.md` §Ticket shape: `## Blocked by` / 「#12, #14 — or "nothing".」. The same file's §Blocking edges says 「On 本機議題 they are a `Blocked by:` line」.

## Blocked by
Blocked by: none

## Notes
- `to-tickets` ships to other projects. The template should defer to the target's tracker file for the local form rather than hard-code this repo's file-name pattern.
- Load `/writing-for-agents` before editing the skill (repo rule).
- Adjudicated bullet:
  - Adjudicated 文件對: docs/agents/issue-tracker.md §本機 vs to-tickets Ticket shape — local tickets use a Blocked by: line, none when empty
