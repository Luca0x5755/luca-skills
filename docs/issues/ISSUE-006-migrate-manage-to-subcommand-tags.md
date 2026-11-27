# 把 `manage.sh`／`manage.ps1` 遷移到子命令標籤

## Done when

- `uninstall` 不再確認；帶 `-y`（`manage.ps1` 為 `-Yes`）仍被接受，結果與不帶相同（PR-OPS-39）。
- `install`、`uninstall`、`status` 都沒有標籤，選單不留標籤欄（PR-OPS-40）。
- 兩支腳本不再出現 `[需確認]`、`CONFIRM_MARK`、`$ConfirmMark` 或 `Confirm = $true`；選單與子命令表的區段外程式碼照骨架改（PR-OPS-43 的 `manage.*` 部分）。
- ops-lib 區段與骨架逐字相同、皆為 v9（PR-OPS-44）。
- `tests/scripts/test-manage.sh`、`test-manage.ps1` 改為鎖住三個子命令的標籤集合皆為空，並斷言 `uninstall -y` 仍可用；`bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；`uninstall` 不再確認的理由在 `docs/decision-log.md` 2026-11-27 那一行。骨架（ISSUE-002～005）已定版，這張照它遷移 `manage.*`。

## Blocked by

Blocked by: ISSUE-003-bash-elevation-check.md, ISSUE-005-ps-elevation-check.md

## Notes

- 移除 `confirm_uninstall`／`Confirm-Uninstall` 的提問，但 `-y`／`-Yes` 的解析要留著；拿掉會讓既有的無人值守呼叫報錯。
- 依新的判斷流程逐一核對三個子命令：移除的連結都能由 `install` 重建，不算刪資料；寫到家目錄不在詞彙表內。結論是三個都無標籤，寫進測試。
- bash 測試在 Linux／WSL 跑，PowerShell 測試在 Windows 跑。
