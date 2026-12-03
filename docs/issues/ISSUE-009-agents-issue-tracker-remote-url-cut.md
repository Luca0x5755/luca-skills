# Cut the remote URL from docs/agents/issue-tracker.md (drift)

## Done when
- `docs/agents/issue-tracker.md` §遠端 no longer spells out the `origin` URL.
- It still says the remote is GitHub, operated with `gh`.
- This is one fact-neutral cut-commit.
- `bash scripts/check.sh` is green, including [12] and the setup-skills template checks.

## Context
drift — found by /audit-truth at aa59e2a. 文件快取資訊, verdict 刪.

- Copy: `docs/agents/issue-tracker.md` §遠端 「GitHub（`origin` 為 `github.com/Luca0x5755/luca-skills`）」.
- Owner: the git remote config (`git remote -v`).

## Blocked by
Blocked by: none

## Notes
- Adjudicated bullet:
  - Adjudicated 刪: docs/agents/issue-tracker.md §遠端 origin URL — owner is git remote config
