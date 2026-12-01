# 切換到 `.ps1` 測試、刪掉舊檔，並擋下 Windows CI 跑 bash

## Done when

- 斷言總數：新測試在本機 Windows 上全過，且 `✓` 的數量不少於舊測試在同一份程式碼上兩個版本合計的數量（PR-OPS-52）。舊測試的數量取自切換前最後一次 CI Windows job 的 log。兩個數字都寫進 PR 或報告。
- 紅燈確認：暫時拿掉 `skeleton.ps1` 的提權檢查，新測試在兩個版本都失敗；放回後全部通過（PR-OPS-53）。
- `tests/scripts/test-ops-script-skeleton-ps.sh` 已刪除（PR-OPS-48 的後半）。
- `.github/workflows/check.yml` 的 Windows job 只用 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 跑 PowerShell 骨架測試，整個 job 沒有 `shell: bash`，也沒有以 `bash` 開頭的 `run:`（PR-OPS-54）。
- `scripts/check.sh` [20]：Windows job 出現 `shell: bash` 或以 `bash` 開頭的 `run:` 時失敗並點名那一行；Windows job 沒有執行 `tests/scripts/test-ops-script-skeleton.ps1` 時也失敗（PR-OPS-55）。用一次暫時改動確認它真的會紅，跑完還原。
- `skills/draft/ops-script/SKILL.md` 寫明 bash 測試與檢查只在 Linux（Windows 上用 WSL）跑、PowerShell 測試只在 Windows 跑，不再寫可以在 Git Bash 跑 bash 指令（PR-OPS-56）；`SKILL.md` 不超過 150 行。
- 舊檔名不再出現在 `.github/`、`scripts/`、`tests/`、`docs/capabilities/`、`CLAUDE.md`（`docs/decision-log.md` 是歷史文件，不改）。
- `docs/capabilities/ops-script.md` 收入 PR-OPS-48～56，〈驗證〉改指向新測試。
- `bash scripts/check.sh` 與 `bash tests/test-tooling.sh` 在 WSL 綠；推上去後 CI 全綠。
- 刪除規格 `docs/issues/ISSUE-001-ps-skeleton-test-runs-on-windows-only.md` 與本票（promise 已進 `docs/capabilities/`）。

## Context

規格：`docs/issues/ISSUE-001-ps-skeleton-test-runs-on-windows-only.md`。ISSUE-002～004 已讓新的 `.ps1` 測試涵蓋舊測試的全部斷言，這張把 CI 切過去、刪舊檔，並用 `check.sh` 守住「Windows CI 不跑 bash」。

## Blocked by

Blocked by: ISSUE-003-ps-test-lib-core-and-pickers.md, ISSUE-004-ps-test-menu-tags-elevation.md

## Notes

- 斷言總數的基準：不要在本機跑舊測試，它是 bash，在 Windows 跑就違反禁令。從 CI 取：ISSUE-002 起 Windows job 同時跑新舊兩支測試，用 `gh run view --log` 或 `gh api .../actions/jobs/<id>/logs` 讀切換前最後一次 Windows job 的 log，數舊測試那一步的 `✓`。
- 改 `SKILL.md` 前先載入 `/writing-for-agents`（`CLAUDE.md`〈寫技能〉）；內文用英文。
- `docs/capabilities/ops-script.md` 是現行文件：不寫票號、日期或「曾經 X 後改 Y」。
- `check.sh` 的新檢查要分得出 Windows job 與 ubuntu job：ubuntu job 本來就用 bash。
