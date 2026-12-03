# Cut remaining GLOSSARY.md copies (drift)

## Done when
- `GLOSSARY.md`:
  - 現行文件 no longer lists its members. It keeps its definition core and points at `docs/agents/domain.md` §現行文件與歷史文件.
  - 本機議題 no longer says 「持久的規格內容與 promise ID 落在真相層，不留在議題裡」. It points at `docs/agents/issue-tracker.md` §本機.
  - 票佇列 no longer carries 「（預設串行，可選平行建置）」.
- 遠端議題's 「外來議題（`/triage`）與 `/wayfinder` 的 map 固定走這裡」 stays (verdict 留).
- This is one fact-neutral cut-commit, and its body carries all four Adjudicated bullets, the 留 included.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a. 文件快取資訊.

- K4 (刪): `GLOSSARY.md` 現行文件 「詞彙表、ADR、capability 檔、合訂本（架構、前端）、測試藍圖、測試狀態，以及 `CLAUDE.md`／`AGENTS.md`」. The owner is `docs/agents/domain.md` §現行文件與歷史文件.
- K5 (刪): `GLOSSARY.md` 本機議題 「持久的規格內容與 promise ID 落在真相層」. The owner is `docs/agents/issue-tracker.md` §本機 「規格的持久內容與 promise ID 在刪除前移入真相層」.
- K6 (留): `GLOSSARY.md` 遠端議題 「外來議題（`/triage`）與 `/wayfinder` 的 map 固定走這裡」. The owners are spread over two skills, and the clause serves as definition.
- K7 (刪): `GLOSSARY.md` 票佇列 「（預設串行，可選平行建置）」. The owner is `skills/core/run-queue/SKILL.md` 「Serial is the default」.

## Blocked by
Blocked by: none

## Notes
- Load `/domain-modeling` before editing.
- Adjudicated bullets:
  - Adjudicated 刪: GLOSSARY.md 現行文件 membership list — owner is docs/agents/domain.md
  - Adjudicated 刪: GLOSSARY.md 本機議題 persistence sentence — owner is docs/agents/issue-tracker.md §本機
  - Adjudicated 留: GLOSSARY.md 遠端議題 /triage and /wayfinder routing — owners span two skills; serves as definition
  - Adjudicated 刪: GLOSSARY.md 票佇列 serial-default parenthetical — owner is run-queue SKILL.md
