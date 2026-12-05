# 退役產物

`/setup-skills` 曾寫進目標專案、上游已不再提供的東西。來源已刪，逐字比對抓不到，重跑時照這張表找。項目永不移除：下游可能跳版升級。只收 `/setup-skills` 自己寫進去的東西；目標專案自己寫的文件裡的舊寫法不入表。

類型：`檔案`（目標是 repo 根起的路徑）、`掛載`（`.claude/settings.json` 裡執行該命令的 hook 條目）、`exclude`（`.git/info/exclude` 裡的一行）。來源是本資料夾裡曾經的範本檔名；沒有範本檔的寫 `—`。

| 類型 | 目標 | 來源 | 起始版本 | 處理 |
| --- | --- | --- | --- | --- |
| 檔案 | `.github/workflows/current-docs-check.yml` | `current-docs-check.yml` | 0.4.0 | 刪除；branch protection 若把它列為 required，提醒使用者一併拿掉 |
| 檔案 | `.github/scripts/check-current-docs.sh` | `check-current-docs.sh` | 0.4.0 | 刪除 |
| exclude | `docs/decision-log.md` | — | 0.4.0 | 檔案已不在才移除該行；檔案還在就告知使用者、不動，免得它變成 untracked 被誤提交 |
