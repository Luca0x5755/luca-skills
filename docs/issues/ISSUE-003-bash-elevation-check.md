# 讓 bash 骨架擋下非 root 執行掛提權的子命令

## Done when

- 掛提權的子命令在非 root 時，進入子命令前結束碼 2、不執行任何步驟，印出 `→ sudo <腳本名> <子命令> <參數...>`；從命令列與從選單進入皆同（PR-OPS-33）。
- 帶 `--dry-run` 也一樣被擋（PR-OPS-35）。
- 不提示密碼，也不以 `sudo` 重新執行腳本（PR-OPS-36）。
- 以 root 執行或子命令沒掛提權時，行為與現在相同。
- `tests/scripts/test-ops-script-skeleton.sh` 有上列斷言；用測試專用的表宣告掛提權的子命令，骨架本身的 `hello`、`clean` 不掛提權。`bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；理由：ADR 0004。ISSUE-002 已讓骨架能解析子命令標籤。

## Blocked by

Blocked by: ISSUE-002-bash-subcommand-tags-tracer.md

## Notes

- `EUID` 是唯讀變數，測試改不了：比照 `_is_tty` 開一個可覆寫的函式（如 `_is_root`），測試經 `SKELETON_LIB=1` 覆寫它。
- 檢查放在 `run_command`（ops-lib 區段外），命令列與選單都會經過那裡；`→` 的寫法沿用等價指令與繼續指令。
- 若檢查要動到 ops-lib 區段，同步進 `scripts/manage.sh`，版號維持 v9。
