# 退役產物

`/setup-skills` 重跑時照 `skills/core/setup-skills/retired.md` 找出目標專案還留著的退役產物，逐筆經使用者同意後清掉；上游刪掉範本時要在同一個 PR 記進清單，靠 review 把關。
服務對象是維護這套技能的人，與使用這些技能的專案維護者。

## Promises

PR-RETIRED-01 — 退役產物記在 `skills/core/setup-skills/retired.md` 的一張表，欄位 `類型 | 目標 | 來源 | 起始版本 | 處理`；類型為檔案、掛載、exclude 三種。項目永不移除。
PR-RETIRED-02 — `/setup-skills` 在 Explore 照清單檢查目標專案，命中依類型判斷（`exclude` 看那一行在不在，不看檔案）；有命中才問 Section H，逐筆點頭，不自動刪；沒命中不問。
PR-RETIRED-03 — `/setup-skills` 只處理自己寫進目標專案的東西；目標專案自己寫的文件內容不改。
PR-RETIRED-04 — retired：刪範本要登記，改由 review 把關。
PR-RETIRED-05 — retired：清單與資料夾的比對，改由 review 把關。

## 驗證

- PR-RETIRED-01～03 沒有機械檢查：清單內容靠 review，其餘是技能執行期行為。
