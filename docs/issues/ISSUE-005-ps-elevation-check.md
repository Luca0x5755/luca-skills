# 讓 PowerShell 骨架擋下非系統管理員執行掛提權的子命令

## Done when

- 掛提權的子命令在目前身分不是 Windows 系統管理員時，進入子命令前結束碼 2、不執行任何步驟，訊息說明要以系統管理員身分開啟 PowerShell，並印出 `-> <腳本名> <子命令> <參數...>`；從命令列與從選單進入皆同（PR-OPS-34）。
- 帶 `-WhatIf` 也一樣被擋（PR-OPS-35）。
- 不觸發 UAC、不以提權方式重新啟動（PR-OPS-36）。
- 是系統管理員或子命令沒掛提權時，行為與現在相同。
- `tests/scripts/test-ops-script-skeleton-ps.sh` 有上列斷言（用測試專用的表），在 5.1 與 7 都通過；`bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；理由：ADR 0004。ISSUE-004 已讓 PowerShell 骨架能解析 `Tags`。

## Blocked by

Blocked by: ISSUE-004-ps-subcommand-tags-tracer.md

## Notes

- 身分檢查用 `[Security.Principal.WindowsPrincipal]...IsInRole(Administrator)`，包成可覆寫的函式（比照 `Test-OpsTty`），測試經 `SKELETON_LIB=1` 覆寫。只支援 Windows。
- 檢查放在 `Invoke-OpsCommand`（區段外），命令列與選單都經過那裡；`->` 寫法沿用等價指令。
- 若動到 ops-lib 區段，同步進 `scripts/manage.ps1`，版號維持 v9。
