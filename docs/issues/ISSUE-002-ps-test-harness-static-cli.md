# 用 `.ps1` 跑起 PowerShell 骨架測試的 STATIC、DOC、CLI 三組

## Done when

- `tests/scripts/test-ops-script-skeleton.ps1` 存在，以 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 執行（PR-OPS-48 的前半；舊 `.sh` 這張先不刪）。
- 每一組 CLI 斷言分別在 `powershell.exe` 與 `pwsh` 的子行程中跑過，輸出點名正在驗證哪個版本（PR-OPS-49）。
- 找不到兩者之一時，點名沒驗證的版本、結束碼 1（PR-OPS-50）；在非 Windows 上執行時不跑任何斷言、結束碼 2，說明只在 Windows 跑（PR-OPS-51）。
- 舊測試 `tests/scripts/test-ops-script-skeleton-ps.sh` 以下各組的每一項斷言，在新測試裡都有對應，且斷言的名稱沿用舊的中文名：
  - `[STATIC] 檔案本身（與 shell 無關）`、`[DOC] 規則寫進文件`（舊檔第 64–117 行）。
  - 每個版本內的 `[STATIC] 解析與 metadata`、`[CLI] 用法與結束碼`、`[CLI] hello、-WhatIf 與結果總表`、`[CLI] 測試接縫 SKELETON_LIB 嚴格比對 "1"`（舊檔第 138–196 行）。
- 每項斷言印一行 `✓`／`✗` 加名稱，最後印總結；有任一 `✗` 時結束碼 1，全過時結束碼 0。
- `.github/workflows/check.yml` 的 Windows job 多一步 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1`；舊的 bash 步驟這張先保留。
- 新測試在本機 Windows 上全過；`bash scripts/check.sh` 在 WSL 綠。

## Context

規格：`docs/issues/ISSUE-001-ps-skeleton-test-runs-on-windows-only.md`。這張是曳光彈：先把 `.ps1` 測試的骨架（斷言輸出、版本迴圈、平台檢查、子行程呼叫）立起來，搬前三組斷言，證明在兩個版本的子行程下跑得通，並接上 CI。其餘各組由 ISSUE-003、004 補齊，ISSUE-005 切換並刪掉舊檔。

## Blocked by

Blocked by: none

## Notes

- 測試只在 Windows 跑：bash 測試在 WSL、PowerShell 測試在 Windows（`CLAUDE.md`）。這張不准在 Git Bash 或 Linux 的 `pwsh` 上跑任何測試。`check.sh` 在 WSL 跑。
- 子行程的寫法有現成範例：`tests/scripts/test-manage.ps1` 用 `Start-Process`／`-EncodedCommand` 啟動另一個 PowerShell，並有 `MANAGE_TEST_SHELL` 切換。stdin 要能餵入（舊測試大量用管線餵答案）。
- 5.1 對管線輸出用 OEM 碼頁，中文會走樣：舊測試的做法是片段與比對一律 ASCII，要斷言中文時覆寫 `Write-Host` 以 UTF-8 寫檔再讀。照搬這個做法。
- 舊測試靠 `cygpath` 換路徑；`.ps1` 直接用 Windows 路徑，不需要它。
- 斷言輔助函式（`verdict`／`expect`／`contains`）與子行程輔助（CLI、LIB）放在檔頭，後面兩張票會沿用，介面要穩。
- 檔案存成 UTF-8 with BOM（`POWERSHELL.md` 的規則）；函式名稱避開 PowerShell 內建別名（`rd`、`rm`、`del`…）。
