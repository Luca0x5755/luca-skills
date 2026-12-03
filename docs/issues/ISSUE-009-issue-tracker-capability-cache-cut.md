# Point PR-TRACKER-02 at the routing criteria instead of copying them (drift)

## Done when
`docs/capabilities/issue-tracker.md` PR-TRACKER-02 no longer restates the routing criteria. It says that work is routed by the criteria at the top of `docs/agents/issue-tracker.md`. The ID is unchanged, and the change goes in a fact-neutral cut-commit. `bash scripts/check.sh` is green.

## Context
drift — 文件快取資訊 found by /audit-truth at 5a596b5. Verdict 刪.

- K17 PR-TRACKER-02 「預期一個 PR 內做完並刪除走本機；需多個 PR、合併後有維護…」. Owner: `docs/agents/issue-tracker.md` §分流判準. PR-TRACKER-01 itself promises that the criteria are written in one place only.

## Blocked by
Blocked by: none

## Notes
- Adjudicated bullet for the closing commit:
  - Adjudicated 刪: issue-tracker.md (capability) PR-TRACKER-02 routing criteria — owner is docs/agents/issue-tracker.md §分流判準
