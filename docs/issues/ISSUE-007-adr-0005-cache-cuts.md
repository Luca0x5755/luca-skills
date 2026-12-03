# Cut ADR 0005's copy of the bash elevation exit codes (drift)

## Done when
In `docs/adr/0005-ops-script-bash-elevates-per-command-while-powershell-elevates-the-whole-process.md`, the exit-code details under 〈決定〉 are replaced by a pointer to PR-OPS-60～62, in a fact-neutral cut-commit. The decision and the rejected alternatives stay. `bash scripts/check.sh` is green.

## Context
drift — 文件快取資訊 found by /audit-truth at 5a596b5. Verdict 刪.

- K12 〈決定〉 「EUID 為 0 且有 `SUDO_USER`…任何子命令都結束碼 2（不分有沒有掛提權，`--help` 照常）」 and 「沒有終端機跑 `sudo -n true`，失敗就結束碼 2」. Owner: `docs/capabilities/ops-script.md` PR-OPS-60～62; `skeleton.sh` `require_elevation`.

## Blocked by
Blocked by: none

## Notes
- The ADR's mention of ops-lib v11 is the version at decision time, not drift. Leave it.
- Adjudicated bullet for the closing commit:
  - Adjudicated 刪: ADR 0005 〈決定〉 bash elevation exit codes — owner is ops-script.md PR-OPS-60～62
