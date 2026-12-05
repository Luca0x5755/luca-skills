# 退役產物

`/setup-skills` 重跑時照 `skills/core/setup-skills/retired.md` 找出目標專案還留著的退役產物，逐筆經使用者同意後清掉；上游刪掉範本卻沒記進清單的 PR，CI 擋下。
服務對象是維護這套技能的人，與使用這些技能的專案維護者。

## Promises

PR-RETIRED-01 — 退役產物記在 `skills/core/setup-skills/retired.md` 的一張表，欄位 `類型 | 目標 | 來源 | 起始版本 | 處理`；類型為檔案、掛載、exclude 三種。項目永不移除。
PR-RETIRED-02 — `/setup-skills` 在 Explore 照清單檢查目標專案，命中依類型判斷（`exclude` 看那一行在不在，不看檔案）；有命中才問 Section H，逐筆點頭，不自動刪；沒命中不問。
PR-RETIRED-03 — `/setup-skills` 只處理自己寫進目標專案的東西；目標專案自己寫的文件內容不改。
PR-RETIRED-04 — PR 的淨差異刪掉 `skills/core/setup-skills/` 的範本檔（`SKILL.md`、`CHECKS.md`、`retired.md` 以外；改名算刪除），而該檔名不在清單的來源欄時，CI 報紅並點名檔案；base 無效時 exit 2。
PR-RETIRED-05 — 清單來源欄列名的檔案還在 `skills/core/setup-skills/` 時，`check.sh` 報紅。

## 驗證

- `bash tests/scripts/test-check-retired.sh`（`tests/test-tooling.sh` [39]）：PR-RETIRED-04。
- `bash scripts/check.sh` [38]：PR-RETIRED-01 的表頭、PR-RETIRED-05，以及 CI 接線。
- PR-RETIRED-02、03 是技能執行期行為，沒有機械檢查。
