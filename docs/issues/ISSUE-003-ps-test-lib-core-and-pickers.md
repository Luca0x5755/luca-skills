# 把 LIB 的基礎函式、逐步模式、繼續指令與挑選器斷言搬進 `.ps1`

## Done when

- 舊測試 `tests/scripts/test-ops-script-skeleton-ps.sh` 第 198–503 行的每一組，在 `tests/scripts/test-ops-script-skeleton.ps1` 裡都有對應，每項斷言沿用舊的中文名，兩個版本都跑：
  - `[LIB] dot-source 護欄`、`Stop-OpsScript`、`Confirm-Ops`、`Assert-OpsTty 與 Test-OpsColor`、`step 與結果計數`。
  - `[STATIC] 停點不走 ShouldProcess／Confirm`。
  - `[LIB v8]` 逐步模式、停點與確認和 `-WhatIf` 互相獨立、`hello` 的步驟說明行、選單的等價指令帶 `-Step`、繼續指令的時機與寫法、互動挑選後補登 `-Pick`，以及 `[CLI v8] 繼續指令走 host 串流`。
  - `[LIB] Select-OpsMulti`、`[LIB v4] 清單格式`、`[LIB v6] Select-OpsOne`、`Resolve-OpsPickOne`、`[LIB v7] Assert-OpsTty 收呼叫端的修法`、`[LIB v6] 子命令選單就是一次 Select-OpsOne`。
- 新測試在本機 Windows 上全過；`bash scripts/check.sh` 在 WSL 綠。

## Context

規格：`docs/issues/ISSUE-001-ps-skeleton-test-runs-on-windows-only.md`。ISSUE-002 已立好 `.ps1` 測試的骨架與斷言輔助函式，這張沿用它們，把舊測試中段的 LIB 斷言搬過來。

## Blocked by

Blocked by: ISSUE-002-ps-test-harness-static-cli.md

## Notes

- 只在 Windows 上跑新測試；不准在 Git Bash 或 Linux 的 `pwsh` 上跑。`check.sh` 在 WSL 跑。
- 這幾組大量用「stdin 餵答案、覆寫 `Write-Host` 以 UTF-8 寫檔再讀」：舊測試的 `step_run`、`host_rc`、`host_text` 是同一個模式的三個變形，搬成一個輔助就好。
- `[CLI v8] 繼續指令走 host 串流` 靠重導 host 串流（`6>$null`、`6>&1`）驗證繼續指令不進成功輸出串流，必須用 `-Command` 執行，不能用 `-File`。
- 輸入 `*` 不會被展開成檔名這條斷言，在 PowerShell 子行程下要重新確認它真的在測展開，不是恆真。
- 與 ISSUE-004 改同一個檔：兩張不要平行做。
