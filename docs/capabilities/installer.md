# 安裝器

兩平台的安裝器（`scripts/manage.sh`、`scripts/manage.ps1`）把 `skills/core/` 與 `skills/draft/` 的技能連進 claude、copilot、codex 的技能目錄，也能移除這些連結或唯讀檢查連結狀態。兩平台的操作方式與安裝目的目錄見 [README 安裝說明](../../README.md#安裝)。服務對象是安裝與維護這套技能的人，以及排程或 CI 這類以代理名稱呼叫安裝器的自動化。
本檔保留已發佈規格的 promise ID；修改行為時沿用原 ID。

## Promises

PR-INSTALL-01 — 兩支腳本無參數且有終端機時，先選動作（install、uninstall、status），再以相同的代理順序選代理：1 claude、2 copilot、3 codex。
PR-INSTALL-02 — 選代理用 ops-lib 的多選器：輸入編號切換勾選（`1 3`、`5-7`；`a` 全選、`n` 全不選），Enter 確定；結果依代理順序，每個代理只處理一次。
PR-INSTALL-03 — install 選定後顯示所選代理並直接安裝，不再要求 y 確認。
PR-INSTALL-04 — 越界編號與不認得的記號忽略；畫面上一個都沒勾就確定（預設勾選見 PR-INSTALL-15）、Ctrl+C 或輸入結束都取消，結束碼 1。
PR-INSTALL-05 — 保留代理名稱參數直接安裝，供自動化使用：`manage <代理>` 等同 `manage install <代理>`。
PR-INSTALL-06 — 保留外來同名技能保護、代理間獨立安裝與 Git Bash/MSYS 防護；MSYS 防護涵蓋 install、uninstall、status，只放行 --help。
PR-INSTALL-07 — uninstall 只移除本 repo 建立的連結（含斷鏈與過期連結）；外來同名技能與非連結的資料夾不動，並列為略過；技能目錄本身保留。
PR-INSTALL-08 — uninstall 不確認；帶 -y（PowerShell 為 -Yes）仍被接受，結果與不帶相同。
PR-INSTALL-09 — install 與 uninstall 支援預演（--dry-run／-WhatIf）：只印將執行的指令，不改動任何檔案。
PR-INSTALL-10 — install 結束前移除本 repo 建立、但名字已不在 core/、draft/ 的過期連結；外來連結與一般資料夾不動。
PR-INSTALL-11 — status 唯讀：分別列出缺少、斷鏈、同名衝突、過期連結；全部正常結束碼 0，否則 1。
PR-INSTALL-12 — 沒有子命令又沒有終端機、缺代理、未知選項，一律印用法並結束碼 2（PowerShell 的未知子命令由參數繫結擋下，結束碼 1）；未知代理結束碼 2，訊息列出可用的代理名稱。
PR-INSTALL-13 — 代理名稱一律經 ops-lib 的名稱挑選比對：可用逗號列多個，重複只處理一次；bash 分大小寫，PowerShell 不分（沿用參數繫結器的行為）。
PR-INSTALL-14 — 有 fail 結束時印的繼續指令帶上代理（命令列給的或互動選的）與原選項，重跑不再詢問代理；從選單進入時，選完代理先印同一行等價指令。
PR-INSTALL-15 — install、uninstall、status 在終端機上選代理時，已有本 repo 建立之連結的代理預設勾選，直接 Enter 即選定它們；只有同名資料夾或外來連結的代理不勾。都沒有時一個不勾，直接 Enter 仍是取消。沒有終端機時不套用預設勾選，仍要給代理名稱。
PR-INSTALL-16 — 選代理時輸入 `q`（不分大小寫）取消，結束碼 1，什麼都不做。

## 驗證

- `tests/scripts/test-manage.sh`：Bash 入口、實際 symlink 與保護行為；互動入口靠測試接縫 `MANAGE_LIB=1` 覆寫 `_is_tty` 模擬終端機。Git Bash 依設計拒絕執行，要在 Linux／macOS／WSL 跑。
- `tests/scripts/test-manage.ps1`：PowerShell 入口；Windows 上驗證實際 Junction 與保護行為，`MANAGE_TEST_SHELL=powershell.exe` 改以 Windows PowerShell 5.1 驗證。
