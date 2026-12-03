# Fix the issue-tracker capability's 驗證 and shape, and cut its evidence copy (drift)

## Done when
- `docs/capabilities/issue-tracker.md` §驗證 no longer says that `check.sh` includes the issues check. It names the `issues-check` workflow (`.github/workflows/issues-check.yml` → `.github/scripts/check-issues.sh`) for the local-ticket check.
- The file has a 服務對象 part, in the order recorded in `docs/agents/domain.md` §Capability 檔形狀.
- The §驗證 note 「PR-TRACKER-04 的 GitHub 非關閉引用 `Refs #N` 為官方文件推論，未實跑驗證；GitLab 的 `Related to #N` 取自官方文件範例」 is cut and pointed at `docs/agents/issue-tracker.md` §遠端.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a.

- C4 (verdict 程式碼對):
  - `docs/capabilities/issue-tracker.md` §驗證 「`bash scripts/check.sh`：PR-TRACKER-14，整體不變量（含 `issues-check` 的本機議題檢查）」.
  - `scripts/check.sh` [12] only checks that the template files exist and that the workflow calls the script. The check itself runs in `.github/workflows/issues-check.yml`.
- C5 (verdict 文件對): `docs/agents/domain.md` §Capability 檔形狀 「檔案依序由五部分組成：1. 現況 … 2. 服務對象 …」. This file has 現況 but no 服務對象.
- K13 文件快取資訊 (verdict 刪): the evidence note above. The owner is `docs/agents/issue-tracker.md` §遠端 (「實跑未驗證」). This repo has no GitLab remote.

## Blocked by
Blocked by: none

## Notes
- C4 and C5 are fact changes. K13 is a fact-neutral cut. Use separate commits.
- For 服務對象, follow the wording style of `docs/capabilities/current-docs.md`.
- Adjudicated bullets:
  - Adjudicated 程式碼對: issue-tracker.md (capability) §驗證 vs check.sh [12] / issues-check.yml — the local-ticket check runs in its own workflow
  - Adjudicated 文件對: domain.md §Capability 檔形狀 vs issue-tracker.md (capability) — 服務對象 is required
  - Adjudicated 刪: issue-tracker.md (capability) §驗證 Refs #N / GitLab evidence note — owner is docs/agents/issue-tracker.md §遠端
