# 把選單、子命令標籤、提權檢查與 `clean` 的斷言搬進 `.ps1`

## Done when

- 舊測試 `tests/scripts/test-ops-script-skeleton-ps.sh` 第 504 行到檔尾的每一組，在 `tests/scripts/test-ops-script-skeleton.ps1` 裡都有對應，每項斷言沿用舊的中文名，兩個版本都跑：
  - `[LIB] 選單行只答「做什麼、要不要確認」`（含選單行不含旗標、不超過 80 欄、描述欄不含括號、各列描述起始欄位相同）。
  - `[LIB v3] Resolve-OpsPick`、`[LIB] Invoke-OpsRun 與 LASTEXITCODE`、`[LIB] 一表三用`。
  - `[LIB v9] Confirm-OpsTags`、`Invoke-OpsRun 的未確認防護`、`經真實分派器 Invoke-OpsCommand`、`提權檢查（PR-OPS-34～36）`。
  - `[STATIC] 子命令標籤集合（PR-OPS-38）與 ValidateSet`、`[CLI v9] clean 端到端`。
- 新測試在本機 Windows 上全過；`bash scripts/check.sh` 在 WSL 綠。

## Context

規格：`docs/issues/ISSUE-001-ps-skeleton-test-runs-on-windows-only.md`。ISSUE-002 已立好 `.ps1` 測試的骨架，這張把舊測試後段搬過來；做完後新測試涵蓋舊測試的全部斷言。

## Blocked by

Blocked by: ISSUE-002-ps-test-harness-static-cli.md

## Notes

- 只在 Windows 上跑新測試；不准在 Git Bash 或 Linux 的 `pwsh` 上跑。`check.sh` 在 WSL 跑。
- 「不超過 80 欄」要算顯示寬度，中日韓字元算 2 欄：舊測試的 `disp_width` 用位元組數與字元數推算，`.ps1` 改成逐字元判斷寬字元即可，結果要與舊的一致。
- 提權檢查這組在舊測試裡覆寫 `Test-OpsAdmin`，並用 AST（`Parser::ParseFile`）檢查骨架不呼叫 `Start-Process`／`RunAs`；照搬，不要退回字串搜尋。
- 用到提權標籤的測試片段，一律先把 `Test-OpsAdmin` 固定為 `$true`；否則在非管理員的開發機上會紅，而以管理員身分跑的 CI 發現不了。
- 與 ISSUE-003 改同一個檔：兩張不要平行做。
