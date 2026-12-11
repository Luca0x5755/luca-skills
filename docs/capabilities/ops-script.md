# 運維腳本骨架

`skills/draft/ops-script/` 的 bash（`skeleton.sh`）與 PowerShell（`skeleton.ps1`）骨架，其 ops-lib 提供**逐步模式**與**繼續指令**：不熟專案的操作者可以逐個**步驟**讀說明、按 Enter 才往下跑；腳本沒做完就停下時，直接點名下一步要打的指令。子命令選單的 0 號列不離開選單就印出 `--help`。bash 版只讓需要 root 的那幾行經 `sudo` 執行，寫進 repo 與家目錄的檔案留在操作者名下；PowerShell 版維持整個行程為系統管理員。寫運維腳本的人複製骨架取得這些行為，`scripts/manage.sh`／`manage.ps1` 只逐字同步 ops-lib 區段。續跑依系統狀態收斂、不做 `--from`。

## Promises

PR-OPS-01 — 帶 `--step`（PowerShell `-Step`）執行子命令時，每次 `step` 呼叫開始前印出該步驟的標題與說明，然後停下等操作者輸入；停點只在 `step`，`run` 前不停。
PR-OPS-02 — 逐步模式下，步驟標題帶流水號，形如 `== 步驟 2：<標題>`；開跑前不印所有步驟的總覽。
PR-OPS-03 — `step "標題" "說明行"...` 接受選填的說明行，說明行只在逐步模式印。不帶 `--step` 時，說明行不印，輸出與結束碼與不帶說明行的 `step` 相同。
PR-OPS-04 — 停點只接受三種輸入：Enter 執行這一步；`a` 執行這一步，之後不再停，但仍照印每步的標題與說明；`q` 離開。沒有跳過選項。其他輸入重問，讀到輸入結束等同 `q`。
PR-OPS-05 — 在停點按 `q`（或讀到輸入結束）時，先印總表，再點名停在哪一個步驟之前，然後以結束碼 1 結束。
PR-OPS-06 — 帶 `--step` 但沒有終端機時，結束碼 2，訊息點名要拿掉 `--step`（PowerShell 為 `-Step`）；不執行任何步驟。
PR-OPS-07 — `--step` 可與 `--dry-run`（PowerShell `-WhatIf`）、`-y`（PowerShell `-Yes`）並用。
PR-OPS-08 — 逐步模式不改變確認：會確認的子命令照常確認（無人值守仍需 `-y`）。同一步驟若有確認，會先在 Enter 停點停一次，再在確認停一次；Enter 永遠不能代替 y。
PR-OPS-09 — `--step` 由各子命令自己解析。`main` 只在唯一參數是 `--step` 時進入選單，並把 `--step` 轉交給選定的子命令。
PR-OPS-10 — PowerShell 的停點由 ops-lib 自寫，不使用 `ShouldProcess`、`-Confirm` 或 `Set-PSDebug`。
PR-OPS-11 — 在逐步模式按 `q` 或讀到輸入結束，以及任何模式下 `finish` 時有任一 fail，都要印出**繼續指令**。bash 的繼續指令走 stderr，stdout 的內容不變；PowerShell 走 `Write-OpsLine`（`Write-Host`，與 `[PASS]` 及總表同一條），成功輸出串流的內容不變。
PR-OPS-12 — 繼續指令依序組成：子命令名、操作者原本給的參數（由 `run_command` 記下），以及子命令在互動中以 `resume_arg`／`Add-OpsResumeArg` 補登的等價參數。原參數裡沒有 `-y`（PowerShell `-Yes`）時，絕不自動加上。
PR-OPS-13 — 正常做完（沒有 fail，也沒有按 q）時，不印繼續指令。
PR-OPS-14 — `SKILL.md` 寫明以下規則一次，bash 與 PowerShell 共用（`POWERSHELL.md` 指向它，函式對照表列出 `skip` 對應 `Write-OpsSkip`、`resume_arg` 對應 `Add-OpsResumeArg`）：每個步驟都必須可重跑；耗時或不可重做的步驟要先查系統狀態，已完成就呼叫 `skip`；步驟說明選填，寫 1–3 行，內容回答「改什麼、重跑會怎樣、停在這裡系統是什麼狀態」。
PR-OPS-15 — 骨架的 `hello` 示範至少有一個步驟帶說明行，並能以 `--step` 跑完。
PR-OPS-16 — retired：由 PR-OPS-44 取代
PR-OPS-17 — PR-OPS-01～13、18～20 在 `tests/` 下的骨架測試有對應斷言，bash 由 `tests/test-tooling.sh` 接上，PowerShell 由 Windows CI 補跑；`bash scripts/check.sh` 通過。
PR-OPS-18 — 從選單進入逐步模式（唯一參數是 `--step`／`-Step`）並選定子命令時，開跑前印的等價指令帶 `--step`（PowerShell `-Step`）。
PR-OPS-19 — 繼續指令與選單等價指令同一種寫法：bash `→ <腳本名> <子命令> <參數...>`，PowerShell `-> <腳本名> <子命令> <參數...>`，腳本名與等價指令相同。
PR-OPS-20 — `hello` 互動挑選目錄後，以 `resume_arg`／`Add-OpsResumeArg` 補登 `--pick <名稱,...>`（PowerShell `-Pick <名稱,...>`），所以它的繼續指令重跑時不再進多選器。
PR-OPS-21 — 選單行的子命令標籤位在名稱之後、描述之前，以一對半形方括號包住、標籤間以一個空白分隔，形如 `export   [停機 提權] 匯出資料`。
PR-OPS-22 — retired：由 PR-OPS-70 取代
PR-OPS-23 — 子命令表中任一列有標籤時，其餘列補空白到全表最寬的標籤欄，各列描述起始欄位相同；全表都沒有標籤時不留標籤欄，名稱後直接接描述。
PR-OPS-24 — bash 的 `--help` 印出的子命令列，標籤文字與選單上的一字不差。
PR-OPS-25 — retired：由 PR-OPS-71 取代
PR-OPS-26 — retired：由 PR-OPS-72 取代
PR-OPS-27 — retired：由 PR-OPS-73 取代
PR-OPS-28 — retired：由 PR-OPS-101 取代
PR-OPS-29 — retired：由 PR-OPS-75 取代
PR-OPS-30 — retired：由 PR-OPS-75 取代
PR-OPS-31 — retired：由 PR-OPS-75 取代
PR-OPS-32 — `confirm`（PowerShell `Confirm-Ops`）仍供 `confirm_change`（`Confirm-OpsChange`）以外的是非題使用，行為不變。
PR-OPS-33 — retired：由 PR-OPS-76 取代
PR-OPS-34 — retired：由 PR-OPS-77 取代
PR-OPS-35 — 提權檢查（`require_elevation`／`Assert-OpsAdmin`）不因 `--dry-run`（PowerShell `-WhatIf`）豁免。
PR-OPS-36 — PowerShell：提權檢查不觸發 UAC，也不以提權方式重新執行腳本。bash 與 PowerShell 都不重新執行腳本自己。
PR-OPS-37 — retired：由 PR-OPS-78 取代
PR-OPS-38 — 骨架測試鎖住每個子命令的標籤集合，空集合也算：`hello` 無標籤、`clean` 為刪資料。
PR-OPS-39 — retired：由 PR-INSTALL-08 取代
PR-OPS-40 — `manage.*` 的測試鎖住每個子命令的標籤集合：`install`、`uninstall`、`status` 皆無標籤，選單不留標籤欄。
PR-OPS-41 — retired：由 PR-OPS-79 取代
PR-OPS-42 — retired：由 PR-OPS-102 取代
PR-OPS-43 — 骨架、`manage.*` 與 `GLOSSARY.md` 不再出現 `[需確認]` 標記與〈需確認〉詞條；〈逐步模式〉不取代子命令改動系統前的確認。
PR-OPS-44 — 骨架、`scripts/manage.sh`、`scripts/manage.ps1` 的 ops-lib 區段版號一致（`grep -rn "BEGIN ops-lib"` 列出的版號都相同），且與骨架逐字相同。
PR-OPS-45 — PR-OPS-21、23、24、32、35、36、38、40、44、47、57、58、61、66～68、70、72、73、75～77、81～85、87～94、96～99、101 在 `tests/` 下的骨架測試或 `manage.*` 測試有對應斷言，bash 由 `tests/test-tooling.sh` 接上，PowerShell 由 Windows CI 補跑；`bash scripts/check.sh` 通過。
PR-OPS-46 — retired：由 PR-OPS-81 取代
PR-OPS-47 — `SKILL.md` 寫明每行最多兩個標籤，超過就拆子命令；拆不開時留誤選代價最高的兩個，`提權` 最先讓位；程式不檢查標籤數。
PR-OPS-48 — PowerShell 骨架測試是 `tests/scripts/test-ops-script-skeleton.ps1`，以 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 執行。
PR-OPS-49 — 沒設 `SKELETON_TEST_SHELL` 時一次執行驗證兩個版本：受測的 `skeleton.ps1` 分別在 `powershell.exe`（5.1）與 `pwsh`（7）的子行程中跑過每一組 CLI 與 LIB 斷言，輸出點名正在驗證哪個版本。`SKELETON_TEST_SHELL` 設為 `powershell.exe` 或 `pwsh` 時只驗那一個版本；設為其他值時不跑任何斷言，點名該值並以結束碼 1 結束。
PR-OPS-50 — 找不到要驗的版本（`powershell.exe` 或 `pwsh`）時，輸出點名沒驗證的版本，並以結束碼 1 結束。
PR-OPS-51 — 在非 Windows 系統上執行時，不跑任何斷言，以結束碼 2 結束，訊息說明這支測試只在 Windows 跑。
PR-OPS-52 — PowerShell 骨架測試涵蓋 PR-OPS-01～13、15、18～21、23、32、35、36、38、44、57、58、66～68、70、72、73、75、77、81、85、87～94、96～99、101，以及 PR-OPS-14、95 在 `SKILL.md`／`POWERSHELL.md` 的措辭、STATIC 與 DOC 兩組檢查。
PR-OPS-53 — 拿掉 `skeleton.ps1` 的提權檢查後，PowerShell 骨架測試在兩個版本都失敗；放回後全部通過（紅燈確認）。
PR-OPS-54 — `.github/workflows/windows.yml` 只放 Windows job，以 `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1` 執行 PowerShell 骨架測試，兩個版本各自跑（job 拆分見該檔的 matrix）；整個檔不出現 `shell: bash`，也沒有以 `bash` 開頭的 `run:`（單行或 `run: |` 區塊的第一行）。推上 `main` 一律跑；PR 只在改到該檔 `on.pull_request.paths` 列出的路徑時跑。
PR-OPS-55 — `check.sh` [20] 在 `windows.yml` 出現 `shell: bash`、以 `bash` 開頭的 `run:`、或不是 `windows-*` 的 `runs-on:` 時失敗，訊息點名那一行；`windows.yml` 不存在、或沒有執行 `tests/scripts/test-ops-script-skeleton.ps1` 時也失敗；`check.yml` 的 ubuntu job 用 bash 不受影響。
PR-OPS-56 — `skills/draft/ops-script/SKILL.md` 寫明 bash 測試與檢查只在 Linux（Windows 上用 WSL）跑、PowerShell 測試只在 Windows 跑，不寫可以在 Git Bash 跑 bash 指令。
PR-OPS-57 — 子命令選單（骨架與 `manage.*`）的最後一列是 `0) help 顯示說明`，與子命令列同一套欄位：編號欄同寬，`help` 補到名稱欄寬，有標籤欄時留空白標籤欄，描述對齊。輸入數值為 0（含 `00`、前後空白）時印出與 `--help`（PowerShell `-Help`）相同的說明，bash 走 stderr、PowerShell 走 host，然後重畫選單；選 0 之後按 `q` 以結束碼 1 結束，不執行任何子命令。
PR-OPS-58 — `select_one`（PowerShell `Select-OpsOne`）收選填的說明參數：bash `--help-with <函式>`，PowerShell `-Help <區塊>`。有給時最後一個項目改畫成 0 號列（列文字由呼叫端排好），0 在迴圈內處理，回傳值只有 1..n 或取消；PowerShell 的說明區塊寫進管線的內容改印到 host，不進回傳值。沒給時不畫 0 號列，0 照舊是無效的選項。
PR-OPS-59 — `SKILL.md` 寫明子命令選單開啟說明參數、其他單選不開，以及從畫面抓子命令列的測試以 `^ +[1-9][0-9]*\) ` 比對，避開 0 號列。`POWERSHELL.md` 的函式對照表列出 `--help-with usage` 對應 `-Help { Write-Usage }`。
PR-OPS-60 — retired：由 PR-OPS-82 取代
PR-OPS-61 — bash：`EUID` 為 0 且 `SUDO_USER` 非空（以 `sudo` 跑整支）時，任何子命令（不論有沒有呼叫 `require_elevation`，骨架與 `manage.sh` 皆同）都在進入前以結束碼 2 結束，不執行任何步驟，並印出不帶 `sudo` 的 `→ <腳本名> <子命令> <參數...>`；`--help` 不受影響。
PR-OPS-62 — retired：由 PR-OPS-83 取代
PR-OPS-63 — retired：由 PR-OPS-84 取代
PR-OPS-64 — retired：由 PR-OPS-85 取代
PR-OPS-65 — retired：由 PR-OPS-86 取代
PR-OPS-66 — `multiselect`（PowerShell `Select-OpsMulti`）收選填的預設勾選：bash `--checked "<編號...>"`（空白或換行分隔），PowerShell `-Checked <編號...>`，編號與它的輸出同形。開啟時這些列畫成 `[x]`，操作者照常切換；Enter 照畫面上的勾選確定。
PR-OPS-67 — 預設勾選的編號不在 1～項目數之內時，不畫清單，以結束碼 1 結束，訊息點名那個編號。
PR-OPS-68 — `multiselect`／`Select-OpsMulti` 輸入 `q`（不分大小寫、可帶前後空白）即取消，與什麼都沒選就 Enter、讀到輸入結束相同：bash 回傳 1、stdout 無輸出，PowerShell 不輸出；提示列寫明 `q 取消`。
PR-OPS-69 — retired：由 PR-OPS-93 取代
PR-OPS-70 — 選單印出的標籤照子命令表宣告的順序原樣印出，不重排；標籤欄寬以 ASCII 一字 1 欄、其餘一字 2 欄計，中英混排時各列描述仍對齊。
PR-OPS-71 — `TAGS.md` 是常見標籤參考：列出常見標籤的判準、英文對照與通常搭配的呼叫，另列通常沒用的詞與理由；不分類，寫明優先沿用同專案其他運維腳本已用的詞。`SKILL.md` 以相對連結指向 `TAGS.md`，不重列判準。
PR-OPS-72 — ops-lib 提供 bash `confirm_change "<提示>"`／PowerShell `Confirm-OpsChange`：帶 `-y`（PowerShell `-Yes`）時不提問、直接通過。
PR-OPS-73 — `confirm_change`／`Confirm-OpsChange` 在沒有 `-y` 且沒有終端機時，以結束碼 2 結束，訊息點名要加 `-y`（PowerShell `-Yes`）。
PR-OPS-74 — retired：由 PR-OPS-101 取代
PR-OPS-75 — `run`、`as_root`（PowerShell `Invoke-OpsRun`）不檢查子命令是否確認過：不論掛什麼標籤，都照常印出並執行指令；`--dry-run`（`-WhatIf`）時只印不執行。
PR-OPS-76 — bash：子命令呼叫 `require_elevation` 時，`EUID` 不為 0 且有終端機就跑一次 `sudo -v`；失敗就以結束碼 1 結束，呼叫之後的步驟都不執行。從命令列與從選單進入皆同。
PR-OPS-77 — PowerShell：子命令呼叫 `Assert-OpsAdmin` 時，目前身分不是 Windows 系統管理員就以結束碼 2 結束，呼叫之後的步驟都不執行，訊息說明要以系統管理員身分開啟 PowerShell，並印出 `-> <腳本名> <子命令> <參數...>`；從命令列與從選單進入皆同。
PR-OPS-78 — retired：由 PR-OPS-94 取代
PR-OPS-79 — `SKILL.md` 寫明標籤的建議流程：新增或修改子命令時，先沿用同專案其他運維腳本已用的詞，再參考 `TAGS.md`，每個詞附上觸發它的程式碼行，交人拍板、不強制；腳本的測試鎖住每個子命令的標籤集合，空集合也算。
PR-OPS-80 — retired：遷移紀錄不寫進技能文件；同步副本的規則見 PR-OPS-102
PR-OPS-81 — 子命令表的標籤寫什麼詞都照樣畫進選單、照樣執行該子命令，不因詞而結束。
PR-OPS-82 — bash：子命令呼叫 `require_elevation` 時，`EUID` 不為 0 且沒有終端機就跑 `sudo -n true`，不提示密碼；失敗就以結束碼 2 結束，呼叫之後的步驟都不執行，修法點名 sudoers 的 NOPASSWD，並印出不帶 `sudo` 的 `→ <腳本名> <子命令> <參數...>`。
PR-OPS-83 — bash：`EUID` 為 0 且沒有 `SUDO_USER`（root 的排程、容器、CI）時，呼叫 `require_elevation` 的子命令照常執行，不呼叫 `sudo`。
PR-OPS-84 — bash：`as_root DRY 指令...` 與 `run` 同形：印出將執行的指令、`DRY=1` 時不執行。已是 root 時直接執行；否則有終端機經 `sudo <指令>`、沒有終端機經 `sudo -n <指令>` 執行，印出的指令就是實際執行的那一行。
PR-OPS-85 — 分派器不依標籤呼叫 `sudo` 或檢查管理員：掛了提權標籤、但沒呼叫 `require_elevation`／`Assert-OpsAdmin` 也沒有 `as_root` 的子命令，以非 root、非管理員照常執行。
PR-OPS-86 — `SKILL.md` 寫明 bash 逐行提權的規則（`as_root`、子命令第一行呼叫 `require_elevation`、拒絕以 `sudo` 跑整支、真正的 root 照常）；`POWERSHELL.md` 寫明整個行程為管理員是刻意與 bash 不同與理由，並列「UAC 輸入另一個管理員帳號」為已知限制；`TAGS.md` 的提權列寫明兩平台各自該呼叫什麼。

PR-OPS-87 — ops-lib 提供 bash `ask_value --flag <旗標> --value <值> [--default <預設輸入>] [--check <函式>] <問句>`／PowerShell `Read-OpsValue -Flag -Value [-Default] [-Check] -Prompt`。旗標有值時只跑檢查：不合格以結束碼 2 結束，訊息點名旗標並附檢查給的理由；合格就採用，不提問、不補登。
PR-OPS-88 — `ask_value`／`Read-OpsValue` 旗標沒值又沒有終端機時，以結束碼 2 結束，修法點名旗標；有預設輸入也不採用。
PR-OPS-89 — `ask_value`／`Read-OpsValue` 在終端機上印作者給的問句，有預設輸入時附上 `[<預設輸入>]`。直接 Enter：有預設輸入就採用，沒有就重問；檢查不合格就印理由後重問；`q` 是普通的值，不是取消。
PR-OPS-90 — `ask_value`／`Read-OpsValue` 在終端機上取得值（含採用預設輸入）時，以 `resume_arg`／`Add-OpsResumeArg` 補登 `<旗標> <值>`。bash 把值放進 `ASK_VALUE`、不印到 stdout；PowerShell 由管線回傳值。
PR-OPS-91 — `ask_value`／`Read-OpsValue` 讀到輸入結束時，印「已取消」與繼續指令（含此前已補登的參數），以結束碼 1 結束，呼叫之後的程式碼不執行。
PR-OPS-92 — 骨架 `hello` 收 `--dir <目錄>`（PowerShell `-Dir`），沒給時以環境變數 `HELLO_DIR` 當旗標值；兩者都沒有時經 `ask_value`／`Read-OpsValue` 提問，預設輸入為 `./hello-out`，無人值守以結束碼 2 結束並點名 `--dir`（`-Dir`）。目錄與項目的提問都在 `建立目錄` 步驟標題之後；逐步模式下先停點、後提問。
PR-OPS-93 — 骨架 `hello` 的互動挑選把輸出目錄下已存在的目錄預設勾選；直接 Enter 選定它們，並照常補登 `--pick`（PowerShell `-Pick`）。
PR-OPS-94 — 骨架有子命令 `clean`，標籤為刪資料：在 `刪除目錄` 步驟標題之後先列出 `hello` 建立、將被刪除的目錄，再以 `以上是 hello 建立的示範目錄，刪了無法復原。刪除？` 呼叫 `confirm_change`／`Confirm-OpsChange`，通過後經 `run` 刪除；`--dry-run`（`-WhatIf`）時只印指令、不詢問、不刪除。
PR-OPS-95 — `SKILL.md` 寫明提問的規則：提問先講原因再問要什麼，附好壞對照範例；放在用到答案的那個步驟裡；自由值一律經 `ask_value`，不可用來問機密。`POWERSHELL.md` 寫明對應的 `Read-OpsValue` 與檢查區塊的形狀。
PR-OPS-96 — 骨架 `clean` 收 `--dir <目錄>`（PowerShell `-Dir`），清除 `hello` 在該目錄下建立的目錄；沒給時依序用環境變數 `HELLO_DIR`、`./hello-out`，不提問。`hello` 的目錄問句寫明 `clean` 要帶同一個 `--dir`（`-Dir`）。
PR-OPS-97 — 有色時，`[PASS]`、`[WARN]`、`[FAIL]` 只有標籤本身上色，依序為綠、黃、紅，標籤後的文字維持預設色；總表重列的 `[WARN]`、`[FAIL]` 標籤同樣上色。`[SKIP]`、總計行、指令回顯、繼續指令與步驟說明行不上色。bash 用一般色（32、33、31），PowerShell 用 ConsoleColor `Green`、`Yellow`、`Red`。
PR-OPS-98 — 每個讀輸入的行以 `? ` 開頭：`confirm`／`confirm_change`、`ask_value` 的問句，`multiselect`、`select_one` 的問句行，以及逐步模式的停點；挑選器最後的 `輸入編號：` 行不加。有色時 `?` 為青色（bash 36、PowerShell `Cyan`），無色時照樣印出不上色的 `?`。
PR-OPS-99 — bash 依 stderr 決定上色：stderr 不是終端機、`NO_COLOR` 非空或 `TERM=dumb` 任一成立就不上色，stdout 是否為終端機不影響。PowerShell 依 stdout 決定，關閉條件相同。
PR-OPS-100 — `SKILL.md` 寫明顏色只表達三種意思（結果的紅黃綠、等待輸入的 `?`、段落的粗體），其餘輸出不上色、用一般色不用亮色、上色看 stderr；`POWERSHELL.md` 寫明 PowerShell 用亮色是刻意與 bash 不同與理由。
PR-OPS-101 — `confirm_change`／`Confirm-OpsChange` 在終端機上只印 `? `、作者給的提示與 `[y/N]`，不從標籤組字；預設 No，只有 y／yes（不分大小寫）通過，讀到輸入結束視同 No。
PR-OPS-102 — `SKILL.md` 寫明同步副本時連區段外的分派器一起換：從 `END ops-lib` 到 `as_root`（PowerShell 到 `Invoke-OpsMenu`），保留該副本自己的子命令表，換完跑該腳本的測試。技能文件不寫逐版遷移紀錄（不出現 `Syncing to v`）。
PR-OPS-103 — `SKILL.md` 不超過 150 行；不計 `\r`，`SKILL.md` 不超過 12000 位元組、`POWERSHELL.md` 不超過 7000 位元組；兩種語言共用的規則只在 `SKILL.md` 寫一次，`POWERSHELL.md` 只寫 PowerShell 不同之處與函式對照表。

## 驗證

- `bash tests/scripts/test-ops-script-skeleton.sh`（CI 由 `tests/test-tooling.sh` [27] 跑）：bash 的 PR-OPS-01～09、11～13、15、18～20，PR-OPS-21、23、24、32、35、38、44、57、58、61、66～68、70、72、73、75、76、81～85、87～94、96～99、101，以及 PR-OPS-14、86、95、100、102 在 `SKILL.md`／`POWERSHELL.md` 的措辭；終端機分支靠 LIB 接縫覆寫 `_is_tty` 模擬，沒有真的 pty，身分分支覆寫 `_is_root` 並設定 `SUDO_USER`，`sudo` 由放在 PATH 前面的假程式記下參數。真實的 sudo（密碼快取、PAM）與檔案所有權沒有自動斷言。PR-OPS-24、61、76、82～84 只在 bash。
- `pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1`（只由 Windows CI 跑，5.1 與 7 各一個平行 job；PR-OPS-48、49、52）：PowerShell 的 PR-OPS-01～13、15、18～20，PR-OPS-21、23、32、35、36、38、44、57、58、66～68、70、72、73、75、77、81、85、87～94、96～99、101，以及 PR-OPS-14、95 在 `SKILL.md`／`POWERSHELL.md` 的措辭；終端機分支靠覆寫 `Test-OpsTty` 模擬，身分分支覆寫 `Test-OpsAdmin`。PR-OPS-77 只在 PowerShell。
- `tests/scripts/test-manage.sh`、`test-manage.ps1`：PR-INSTALL-08（`uninstall` 不確認）、PR-OPS-40、57（`manage.*` 的選單），PR-OPS-61 在 `manage.sh` 的拒絕，以及 PR-OPS-44 的 `manage.*` 逐字同步。
- `bash scripts/check.sh`：PR-OPS-17 的整體不變量；[40] 守 PR-OPS-103（文件行數與位元組上限）；[20] 守 PR-OPS-54、55（`windows.yml` 只放 Windows job、不跑 bash、有跑 PowerShell 骨架測試）；PR-OPS-54 的路徑過濾沒有自動斷言。
- PR-OPS-49 的版本選擇與 PR-OPS-50、51 靠 `SKELETON_TEST_SHELL` 與測試專用環境變數 `SKELETON_TEST_HIDE`、`SKELETON_TEST_FAKE_OS` 手動走過對應分支；PR-OPS-53 是紅燈確認（暫時拿掉提權檢查跑一次）。三者都沒有自動斷言。
- PR-OPS-43、47、56、59、71、79 是文件規則，靠審查與 grep 驗證，沒有自動斷言；PR-OPS-43 另有骨架測試與 `manage.*` 測試的反向斷言（不該再出現 `[需確認]`）。
- PR-OPS-07、08 由 `tests/scripts/test-ops-script-skeleton.sh`、`.ps1` 驗證，骨架本身帶 `-y`（PowerShell `-Yes`）：`--step` 與 `--dry-run` 並用，bash 在 CLI 層跑過（`[CLI v8]` 區塊），PowerShell 的 `-Step` 與 `-WhatIf` 並用以 LIB 片段驗證（`[LIB v8] 停點與確認、-WhatIf 互相獨立`）；Enter 停點和確認互相獨立，兩個版本都以 LIB 片段驗證（bash 的 `[LIB v8] 兩道閘門分開`、PowerShell 同一個 `[LIB v8]` 區塊），其中帶 `-y` 時 Enter 停點仍會停只有 bash 有斷言。
