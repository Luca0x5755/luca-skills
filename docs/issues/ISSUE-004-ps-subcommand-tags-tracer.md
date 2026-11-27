# 讓 PowerShell 骨架的 `clean [刪資料]` 端到端可用

## Done when

- `skeleton.ps1` 的 `$SubCommands` 以 `Tags = @(...)`（顯示文字）宣告標籤，不再有 `Confirm` 欄；選單列出 `hello`（無標籤）與 `clean`（`[刪資料]`），格式、順序、補空白同 bash（PR-OPS-21～23）。
- 表外的詞，畫選單或執行該子命令都結束碼 1，點名那個詞與子命令名（PR-OPS-46）。
- ops-lib 有 `Confirm-OpsTags`：帶 `-Yes` 不問就過；沒 `-Yes` 又沒終端機時結束碼 2 並點名 `-Yes`；終端機上提示以「這會刪資料。」開頭，預設 No（PR-OPS-26～28）。
- 掛後果標籤的子命令沒通過 `Confirm-OpsTags` 就呼叫 `Invoke-OpsRun` 時，指令不執行、結束碼 1、點名子命令名與 `Confirm-OpsTags`；`-WhatIf` 不受此限；沒掛後果標籤的照舊（PR-OPS-29～31）。`Confirm-Ops` 不變（PR-OPS-32）。
- `clean` 先列出 `hello` 建的目錄，再 `Confirm-OpsTags`，再經 `Invoke-OpsRun` 刪除；`-WhatIf` 只印（PR-OPS-37）。
- `tests/scripts/test-ops-script-skeleton-ps.sh` 鎖住 `hello` 無標籤、`clean` 為刪資料，並為上列 promise 各有斷言（PR-OPS-38）；`[需確認]` 相關斷言改寫。在 5.1 與 7 都通過。
- ops-lib 區段標 v9，逐字複製進 `scripts/manage.ps1`；`tests/scripts/test-manage.ps1` 與 `bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；理由：ADR 0004。這是 ISSUE-002 的 PowerShell 版，兩者互不依賴，可平行做。

## Blocked by

Blocked by: none

## Notes

- 與 bash 不同：`Invoke-OpsRun` 在 ops-lib 區段**內**，所以未確認防護也在區段內；選單（`Invoke-OpsMenu`、`Format-OpsMenuDesc`、`$ConfirmMark`）與 `Invoke-OpsCommand` 在區段外。
- 骨架現在沒有 `-Yes`，`clean` 要加；`ValidateSet` 是字面值，要與 `$SubCommands` 同步（測試會比對）。
- 檔案必須 UTF-8 with BOM（見 `POWERSHELL.md`）；不要用 5.1 沒有的語法。
- `manage.ps1` 這張只同步 ops-lib 區段；子命令表與 `uninstall` 留給 ISSUE-006。
- PowerShell 測試在 Windows 跑。
