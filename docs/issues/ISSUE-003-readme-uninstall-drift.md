# Make the README install notes say uninstall does not confirm (drift)

## Done when
- `README.md` §安裝 no longer says that `uninstall` confirms first, or that blank input, comma input or an invalid number re-prompts.
- It states what `scripts/manage.sh` and `scripts/manage.ps1` do, as promised by `docs/capabilities/installer.md` PR-INSTALL-04 and PR-INSTALL-08.
- `bash scripts/check.sh` is green, [21] included.

## Context
drift — found by /audit-truth at aa59e2a. Verdict 程式碼對.

- `README.md` §安裝 「`uninstall` 會先確認一次（預設不移除）；空白輸入、逗號輸入或無效編號會提示並重問」.
- `docs/capabilities/installer.md`:
  - PR-INSTALL-08 「uninstall 不確認」.
  - PR-INSTALL-04 「越界編號與不認得的記號忽略；什麼都沒選就確定、Ctrl+C 或輸入結束都取消，結束碼 1」.
- `scripts/manage.sh` `cmd_uninstall` never calls `confirm_tags`.
- The README's own command list says 「移除本 repo 建立的連結，不確認」.

## Blocked by
Blocked by: none

## Notes
- Read both `manage.sh` (`multiselect`, `_ms_apply`) and `manage.ps1` before rewording. Do not invent behaviour.
- Adjudicated bullet:
  - Adjudicated 程式碼對: README §安裝 vs installer.md PR-INSTALL-04/08 and manage.* — uninstall does not confirm and bad tokens are ignored
