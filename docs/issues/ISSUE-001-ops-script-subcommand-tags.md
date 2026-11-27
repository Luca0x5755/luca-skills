# 運維腳本的子命令標籤：取代 `[需確認]`，由標籤驅動確認與提權檢查

Blocked by: none

## Why

運維腳本的選單用 `[需確認]` 標出會停下來問的子命令，但它只說「會問」、不說「為什麼問」。一支遷移腳本的子命令全都會停服務、搬資料，每行都標了 `[需確認]`，這一欄分辨不出任何東西。操作者挑子命令時要知道的是後果（會停機、會覆寫資料）與前提（要 root、要連網）。另外，`[需確認]` 只是顯示，跟 `confirm` 呼叫各自手寫，作者漏寫確認不會被擋。

## Scope

- 兩份骨架（`skeleton.sh`、`skeleton.ps1`）的選單、`--help`、ops-lib 改用**子命令標籤**；ops-lib 升 v9。
- ops-lib 新增帶後果的確認函式、`run` 的未確認防護、分派器的提權檢查。
- 骨架新增示範子命令 `clean`。
- `scripts/manage.sh`、`scripts/manage.ps1` 同步 ops-lib v9 並遷移子命令表。
- 新增 `skills/draft/ops-script/TAGS.md`；`SKILL.md`、`POWERSHELL.md` 改寫相關規則。
- `GLOSSARY.md` 移除〈需確認〉、改寫〈逐步模式〉；`docs/capabilities/ops-script.md` 改寫 PR-OPS-08、退役 PR-OPS-16、收入本規格的 promise。
- 兩個平台的骨架測試與 `manage.*` 測試。

## Promises

PR-OPS-08 — 逐步模式不改變確認：會確認的子命令照常確認（無人值守仍需 `-y`）。同一步驟若有確認，會先在 Enter 停點停一次，再在確認停一次；Enter 永遠不能代替 y。（僅改措辭，取代原句「帶 `[需確認]` 的子命令照常走 `confirm`」）
PR-OPS-16 — retired：由 PR-OPS-44 取代
PR-OPS-21 — 選單行的子命令標籤位在名稱之後、描述之前，以一對半形方括號包住、標籤間以一個空白分隔，形如 `export   [停機 提權] 匯出資料`。
PR-OPS-22 — 選單印出的標籤依詞彙表順序排列：後果標籤在前（停機、重啟、覆寫、刪資料、斷線、計費、對外），前提標籤在後（提權、連網、跨機）。
PR-OPS-23 — 子命令表中任一列有標籤時，其餘列補空白到全表最寬的標籤欄，各列描述起始欄位相同；全表都沒有標籤時不留標籤欄，名稱後直接接描述。
PR-OPS-24 — bash 的 `--help` 印出的子命令列，標籤文字與選單上的一字不差。
PR-OPS-25 — `TAGS.md` 列出十個標籤，每個寫明類別（後果或前提）、判準與英文對照；另列落選詞與理由。`SKILL.md` 與 `POWERSHELL.md` 以相對連結指向 `TAGS.md`，不重列十個詞的判準。
PR-OPS-26 — ops-lib 提供 bash `confirm_tags "<提示>"`／PowerShell `Confirm-OpsTags`：帶 `-y`（PowerShell `-Yes`）時不提問、直接通過。
PR-OPS-27 — `confirm_tags`／`Confirm-OpsTags` 在沒有 `-y` 且沒有終端機時，以結束碼 2 結束，訊息點名要加 `-y`（PowerShell `-Yes`）。
PR-OPS-28 — `confirm_tags`／`Confirm-OpsTags` 在終端機上的提示以「這會<該子命令的後果標籤，以「、」分隔>。」開頭，接著是作者給的提示；預設 No，只有 y／yes（不分大小寫）通過，讀到輸入結束視同 No。
PR-OPS-29 — 掛後果標籤的子命令，尚未通過 `confirm_tags`／`Confirm-OpsTags` 就呼叫 `run`（PowerShell 對應的執行函式）時，指令不執行，以結束碼 1 結束，訊息點名子命令名與 `confirm_tags`（PowerShell `Confirm-OpsTags`）。
PR-OPS-30 — `--dry-run`（PowerShell `-WhatIf`）時，`run` 不因未確認而拒絕，照常只印指令。
PR-OPS-31 — 沒掛後果標籤的子命令（含只掛前提標籤的），`run` 不要求確認。
PR-OPS-32 — 原本的 `confirm`（PowerShell `Confirm-Ops`）保留，行為不變。
PR-OPS-33 — bash：掛提權的子命令在 `EUID` 不為 0 時，進入子命令前以結束碼 2 結束，不執行任何步驟，並印出 `→ sudo <腳本名> <子命令> <參數...>`；從命令列與從選單進入皆同。
PR-OPS-34 — PowerShell：掛提權的子命令在目前身分不是 Windows 系統管理員時，進入子命令前以結束碼 2 結束，不執行任何步驟，訊息說明要以系統管理員身分開啟 PowerShell，並印出 `-> <腳本名> <子命令> <參數...>`；從命令列與從選單進入皆同。
PR-OPS-35 — 提權檢查不因 `--dry-run`（PowerShell `-WhatIf`）豁免。
PR-OPS-36 — 提權檢查不提示輸入密碼，也不以 `sudo` 或提權方式重新執行腳本。
PR-OPS-37 — 骨架有子命令 `clean`，標籤為刪資料：先列出 `hello` 建立、將被刪除的目錄，再呼叫 `confirm_tags`／`Confirm-OpsTags`，通過後經 `run` 刪除；`--dry-run`（`-WhatIf`）時只印指令、不刪除。
PR-OPS-38 — 骨架測試鎖住每個子命令的標籤集合，空集合也算：`hello` 無標籤、`clean` 為刪資料。
PR-OPS-39 — `manage.sh`／`manage.ps1` 的 `uninstall` 不再確認；帶 `-y`（PowerShell `-Yes`）仍被接受，結果與不帶相同。
PR-OPS-40 — `manage.*` 的測試鎖住每個子命令的標籤集合：`install`、`uninstall`、`status` 皆無標籤，選單不留標籤欄。
PR-OPS-41 — `SKILL.md` 與 `POWERSHELL.md` 寫明判斷流程：新增或修改子命令時對照 `TAGS.md` 逐一判斷，每個標籤附上觸發它的程式碼行，沒有就寫「無」，交人拍板；腳本的測試鎖住每個子命令的標籤集合，空集合也算。
PR-OPS-42 — `SKILL.md` 寫明遷移規則：既有腳本同步到 ops-lib v9 時，在同一變更裡把 `[需確認]` 子命令列遷移成子命令標籤；`[需確認]` 不是合法標籤。
PR-OPS-43 — 骨架、`manage.*` 與 `GLOSSARY.md` 不再出現 `[需確認]` 與〈需確認〉詞條；〈逐步模式〉改為不取代後果標籤的確認。
PR-OPS-44 — 骨架、`scripts/manage.sh`、`scripts/manage.ps1` 的 ops-lib 區段都標 v9，且與骨架逐字相同；`grep -rn "BEGIN ops-lib"` 列出的版號一致。
PR-OPS-45 — PR-OPS-21～24、26～40、44、46 在 `tests/` 下的骨架測試或 `manage.*` 測試有對應斷言，bash 由 `tests/test-tooling.sh` 接上，PowerShell 由 Windows CI 補跑；`bash scripts/check.sh` 通過。
PR-OPS-46 — 子命令表宣告了詞彙表外的詞時，畫選單或執行該子命令都以結束碼 1 結束，訊息點名那個詞與子命令名。
PR-OPS-47 — `SKILL.md` 寫明每行最多三個標籤，超過就拆子命令；程式不檢查標籤數。

## Out of scope

- **耗時、高負載、改系統、機密等詞**：不收進詞彙表，理由見 ADR 0004；需要時寫在 `--help`。
- **Linux／macOS 上的 pwsh 提權檢查**：`POWERSHELL.md` 以 Windows 上的 5.1 與 7 為準。
- **代為取得權限**（呼叫 `sudo`、UAC 重新啟動）：無人值守會卡住，兩個平台行為不對稱。
- **`[需確認]` 相容層**：舊標記不被接受，同步時一次遷移。
- **其他專案裡的腳本複本**：各專案下次同步 ops-lib 時依 PR-OPS-42 自行遷移，本變更不代改。
- **骨架內建英文顯示文字**：英文對照只列在 `TAGS.md`，翻譯時由腳本作者改對照表與子命令列。
- **每個子命令各自的 `--help`**：維持既有決定，太重。

## Decisions

- 用封閉詞彙的子命令標籤取代 `[需確認]`，確認由後果標籤推導並由 `run` 強制，提權由分派器在進子命令前檢查 — 見 ADR 0004（含否決的保留需確認、自由標籤、收更多詞、進子命令前自動確認、只靠測試、代為 sudo）。
- 標籤以顯示文字宣告，與選單和 `--help` 一字不差；否決以英文鍵宣告 — bash `--help` 原樣印 `#/` 標頭，英文鍵會讓兩者對不上。
- 重啟屬後果標籤、觸發確認；否決列為前提或不收 — 正式環境的中斷再短也該由人挑時機，排程本就要明寫 `-y`。
- `uninstall` 不再確認、保留接受 `-y` — 見 `docs/decision-log.md` 2026-11-27。
- 提權檢查在 `--dry-run` 也做；否決豁免 — 「先查狀態、已完成就 skip」可能本身就要 root，dry-run 過了正式跑卻被擋會誤導。
- 骨架新增 `clean` 示範，`hello` 維持無標籤；否決只寫在文件裡 — 骨架沒示範，代理會自寫一套。
- PR-OPS-08 只改措辭沿用 ID；PR-OPS-16 因版號 v8→v9 意思改變而退役；PR-OPS-17 不動，新 ID 的測試對應由 PR-OPS-45 承諾。

- 表外的詞視為腳本錯誤，結束碼 1；否決另開結束碼 — 測試第一次跑就抓到，操作者不會遇到。
- 每行最多三個標籤只寫成規則；否決執行時報錯 — 超過三個是設計問題，人審得出來。

## Open questions
