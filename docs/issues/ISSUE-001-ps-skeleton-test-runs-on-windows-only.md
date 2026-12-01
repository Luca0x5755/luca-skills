# PowerShell 骨架測試改成 `.ps1`，Windows CI 不再跑 bash

## Why

測試與 CI 嚴禁跨系統：bash 測試只在 Linux 跑，PowerShell 測試只在 Windows 跑。PowerShell 骨架測試 `tests/scripts/test-ops-script-skeleton-ps.sh` 本身是用 bash 寫的，不管在哪裡跑都犯其中一條。上一輪已經讓它不再在 Linux 上跑，但 CI 的 Windows job 仍以 `shell: bash` 驅動它，等於 Windows 上跑 bash。它的結果跟著 Git Bash 的行為走（路徑轉換、`fork` 模擬、管線編碼），不是 PowerShell 自己的行為。

## Scope

- 以 `.ps1` 重寫 PowerShell 骨架測試，涵蓋舊測試的全部斷言，刪除舊的 `.sh`。
- CI 的 Windows job 改用 `pwsh` 執行新測試。
- `check.sh` [20] 擋 Windows job 跑 bash，並改指向新測試檔。
- `skills/draft/ops-script/SKILL.md` 的測試規則不再允許在 Git Bash 跑 bash 指令。
- `docs/capabilities/ops-script.md`〈驗證〉、`CLAUDE.md`（如有提到舊檔名）同步改。

## Promises

PR-OPS-48 — PowerShell 骨架測試是 `tests/scripts/test-ops-script-skeleton.ps1`，以 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 執行；repo 內不再有 `tests/scripts/test-ops-script-skeleton-ps.sh`。
PR-OPS-49 — 一次執行驗證兩個版本：受測的 `skeleton.ps1` 分別在 `powershell.exe`（5.1）與 `pwsh`（7）的子行程中跑過每一組 CLI 與 LIB 斷言，輸出點名正在驗證哪個版本。
PR-OPS-50 — 找不到 `powershell.exe` 或 `pwsh` 其中之一時，輸出點名沒驗證的版本，並以結束碼 1 結束。
PR-OPS-51 — 在非 Windows 系統上執行時，不跑任何斷言，以結束碼 2 結束，訊息說明這支測試只在 Windows 跑。
PR-OPS-52 — 新測試對舊測試的每一項斷言都有對應：PR-OPS-01～13、15、18～23、26～32、34～38、44、46，以及 PR-OPS-14 在 `POWERSHELL.md` 的措辭、STATIC 與 DOC 兩組檢查；斷言總數不少於舊測試在 Windows 上兩個版本合計的數量。
PR-OPS-53 — 拿掉 `skeleton.ps1` 的提權檢查後，新測試在兩個版本都失敗；放回後全部通過（紅燈確認）。
PR-OPS-54 — `.github/workflows/check.yml` 的 Windows job 以 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 執行新測試，整個 job 不出現 `shell: bash`，也沒有以 `bash` 開頭的 `run:`。
PR-OPS-55 — `check.sh` [20] 在 Windows job 出現 `shell: bash`、或以 `bash` 開頭的 `run:` 時失敗，訊息點名那一行；Windows job 沒有執行 `tests/scripts/test-ops-script-skeleton.ps1` 時也失敗。
PR-OPS-56 — `skills/draft/ops-script/SKILL.md` 寫明 bash 測試與檢查只在 Linux（Windows 上用 WSL）跑、PowerShell 測試只在 Windows 跑，不再寫可以在 Git Bash 跑 bash 指令。

## Out of scope

- **hook 與 `check.sh` 在 Git Bash 上跑**：禁令限定在測試與 CI，`.claude/settings.json` 的 hook 照舊。
- **`skills/draft/writing-hooks/SKILL.md` 的〈Cross-platform: this repo runs on Git Bash〉**：講的是 hook，不在禁令內。
- **`test-manage.ps1`**：已經只在 Windows 用 `pwsh` 跑，不動。
- **骨架本身的行為**：只換測試的寫法，`skeleton.ps1` 不改。

## Decisions

- 測試與 CI 不跨系統，hook 與 `check.sh` 不在此限 — 見 `docs/decision-log.md` 2026-11-30；否決全面禁止（會讓這台機器上所有 hook 停擺）。
- 拆成兩個 PR：上一輪先讓 Linux 不跑 PowerShell，這份規格處理 Windows 上的 bash；否決一次做完 — 改寫量大，會讓已完成的功能一直卡在紅燈。
- 用 `.ps1` 重寫，不是用 `.ps1` 包一層去呼叫 bash — 包一層仍是 Windows 上跑 bash。
- 5.1 與 7 在同一支測試裡以子行程各跑一輪，CI 只用一個 `pwsh` 步驟；否決像 `test-manage.ps1` 那樣靠環境變數分兩個步驟 — 舊測試本來就是一次跑兩個版本，沿用它，單次執行就驗到兩個版本。
- 檔名 `test-ops-script-skeleton.ps1`；否決沿用 `-ps` 後綴 — 和 bash 版只差副檔名，對應一眼看得出來，`-ps` 與 `.ps1` 重複。
- 缺一個版本時結束碼 1；否決沿用舊測試的略過後繼續 — 舊測試自己寫著「不算通過」，沒驗到的版本不該是綠燈。
- 在非 Windows 上主動拒絕、結束碼 2；否決不處理 — 禁令由測試自己守住，Linux 的 `pwsh` 跑出來的結果不可信。

## Open questions
