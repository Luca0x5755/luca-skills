# Fix the ops-script 驗證 -y claim and cut its version and duplicate promise (drift)

## Done when
- `docs/capabilities/ops-script.md` §驗證 no longer says 「骨架沒有 `-y`／`-Yes` 參數」. It says how PR-OPS-07 and PR-OPS-08 are actually verified today, read from `tests/scripts/test-ops-script-skeleton.*`.
- The 現況 paragraph says 「ops-lib」 without a version number. The rest of the paragraph stays: it carries an `Adjudicated 留`.
- PR-OPS-39 no longer restates the installer's uninstall behaviour. It points at `docs/capabilities/installer.md` PR-INSTALL-08, and the ID is handled per PR-TRUTH-11 (never reused). PR-INSTALL-08 drops 「（同 PR-OPS-39）」.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a.

C2 (verdict 程式碼對):
- `docs/capabilities/ops-script.md` §驗證 「骨架沒有 `-y`／`-Yes` 參數，PR-OPS-07、08 的並用以 LIB 片段與「Enter 停點和確認互相獨立」驗證」.
- `skills/draft/ops-script/skeleton.sh` `cmd_clean` — `-y) YES=1 ;;`. `skeleton.ps1` param block — `[switch]$Yes`.

文件快取資訊 (verdict 刪):
- K10 `docs/capabilities/ops-script.md` 現況 「其 ops-lib v12 提供**逐步模式**與**繼續指令**」. The owner is the `BEGIN ops-lib v12` markers in the skeletons and `scripts/manage.*`.
- K15 `docs/capabilities/ops-script.md` PR-OPS-39 「`manage.sh`／`manage.ps1` 的 `uninstall` 不確認；帶 `-y`（PowerShell `-Yes`）仍被接受，結果與不帶相同」. It is the same as `docs/capabilities/installer.md` PR-INSTALL-08, which is the owner.

## Blocked by
Blocked by: none

## Notes
- C2 is a fact change. K10 and K15 are a fact-neutral cut-commit. Use separate commits.
- The prior `Adjudicated 留: ops-script.md 現況 paragraph restating ADR 0005` covers the restatement, not the literal version number.
- Adjudicated bullets:
  - Adjudicated 程式碼對: ops-script.md §驗證 vs skeleton.sh cmd_clean / skeleton.ps1 $Yes — the skeleton does take -y／-Yes
  - Adjudicated 刪: ops-script.md 現況 literal ops-lib v12 — owner is the ops-lib BEGIN markers
  - Adjudicated 刪: ops-script.md PR-OPS-39 duplicate of installer uninstall — owner is installer.md PR-INSTALL-08
