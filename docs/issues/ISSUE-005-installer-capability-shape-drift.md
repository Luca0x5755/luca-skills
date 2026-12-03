# Give the installer capability file its 現況 and 服務對象 parts (drift)

## Done when
- `docs/capabilities/installer.md` opens with a 現況 part and a 服務對象 part, in the order recorded in `docs/agents/domain.md` §Capability 檔形狀. The pointer to the README install notes may stay inside 現況.
- No promise text changes.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a. Verdict 文件對 (C5).

- `docs/agents/domain.md` §Capability 檔形狀 「檔案依序由五部分組成：1. 現況 … 2. 服務對象 …」.
- `docs/capabilities/installer.md` opens with only 「兩平台的操作方式與安裝目的目錄見 README 安裝說明」. It has no 現況 and no 服務對象.

## Blocked by
Blocked by: ISSUE-002-ops-script-capability-drift.md (it edits PR-INSTALL-08 in this file)

## Notes
- 現況 states what the installer does today, from `scripts/manage.sh` and `scripts/manage.ps1`. Do not copy promise text into it.
- Adjudicated bullet:
  - Adjudicated 文件對: domain.md §Capability 檔形狀 vs installer.md — 現況 and 服務對象 are required
