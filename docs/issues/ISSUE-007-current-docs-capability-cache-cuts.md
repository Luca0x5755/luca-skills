# Cut current-docs.md copies of the classification template (drift)

## Done when
- `docs/capabilities/current-docs.md`:
  - PR-DOCS-01 no longer enumerates the members of the two document classes or the out-of-scope list. It keeps the commitment that each document belongs to exactly one class, and points at `skills/core/setup-skills/docs-classification.md`.
  - PR-DOCS-02 no longer restates the ban list. It points at the same template.
  - Both IDs are unchanged.
- This is one fact-neutral cut-commit.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a. 文件快取資訊, both verdicts 刪.

- K11: `docs/capabilities/current-docs.md` PR-DOCS-01 「現行文件（`GLOSSARY.md`、ADR、capability 檔、架構與前端合訂本、測試藍圖、測試狀態、`CLAUDE.md`／`AGENTS.md`）與歷史文件（git 歷史、PR／MR 內文）…」. The owner is `skills/core/setup-skills/docs-classification.md`.
- K12: `docs/capabilities/current-docs.md` PR-DOCS-02 「現行文件不寫票號、議題編號、工作日期、遷移紀錄、教訓與「曾經 X 後改 Y」…」. The owner is `docs-classification.md`. This is the same class as the prior `Adjudicated 刪: GLOSSARY.md 現行文件 ban list`.

## Blocked by
Blocked by: none

## Notes
- Adjudicated bullets:
  - Adjudicated 刪: current-docs.md PR-DOCS-01 class membership lists — owner is docs-classification.md
  - Adjudicated 刪: current-docs.md PR-DOCS-02 ban list — owner is docs-classification.md
