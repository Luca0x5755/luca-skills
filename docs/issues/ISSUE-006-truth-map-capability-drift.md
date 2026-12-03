# Give truth-map.md its 服務對象 and cut PR-TRUTH-14's copy of the shape (drift)

## Done when
- `docs/capabilities/truth-map.md` has a 服務對象 part, in the order recorded in `docs/agents/domain.md` §Capability 檔形狀.
- PR-TRUTH-14 no longer lists the shape's parts in parentheses. The commitment stays: `/setup-skills` writes the shape into the target's `docs/agents/domain.md`, and the named skills read it there. The ID is unchanged.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a.

- C5 (verdict 文件對): `docs/agents/domain.md` §Capability 檔形狀 「1. 現況 … 2. 服務對象 …」. `truth-map.md` has 現況 but no 服務對象.
- K14 文件快取資訊 (verdict 刪): `docs/capabilities/truth-map.md` PR-TRUTH-14 「capability 檔形狀（現況、服務對象、`## 規格章節`、`## Promises`，含 PR-TRUTH-09 的行格式，以及選用的 `## 驗證`）」. The owner is `skills/core/setup-skills/capability-shape.md`. The copy has already drifted: it lists `## 規格章節` as required, but it is now optional.

## Blocked by
Blocked by: none

## Notes
- C5 is a fact change. K14 is a fact-neutral cut. Use separate commits.
- Adjudicated bullets:
  - Adjudicated 文件對: domain.md §Capability 檔形狀 vs truth-map.md — 服務對象 is required
  - Adjudicated 刪: truth-map.md PR-TRUTH-14 shape part list — owner is capability-shape.md
