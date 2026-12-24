# 真相地圖

合訂本（`docs/03_architecture_design.md`、`docs/05_frontend_spec.md`）只引用承諾 ID，承諾內文只住 capability 檔；標題帶能力標記，並與 capability 檔的 `## 規格章節` 雙向比對。比對由 `/setup-skills` Section G 安裝到目標專案的 `check-truth-map.sh` 強制，capability 檔形狀由 `/setup-skills` 寫進目標專案的 `docs/agents/domain.md`。
本檔保留已發佈規格的 promise ID；只改措辭沿用原 ID，意思改了就換新 ID。
服務對象是維護這套技能的人，與用 `/to-architecture`、`/frontend-spec`、`/implement`、`/bootstrap-truth` 維護真相層的專案維護者。

## Promises

PR-TRUTH-01 — `to-architecture` 與 `frontend-spec` 寫入 `03`／`05` 時只引用承諾 ID，不重述承諾內文；`implement` 落地行為規則時只寫進 capability 檔，「或合訂本章節」的退路移除。
PR-TRUTH-02 — `05` 的每一頁恰好四項：使用者故事、主導區域、承諾 ID、board 名單。可測的互動細節回上游登記成承諾；純視覺細節畫在 board 上。
PR-TRUTH-03 — `05` 不含 `- [ ]` 或 `- [x]` 行；檢查腳本遇到即報紅。
PR-TRUTH-04 — 專案已有 schema 程式碼時，`03` 的資料模型只列實體、擁有者、關係與判斷型約束；欄位型別與種子／設定預設值改成指向程式檔。
PR-TRUTH-05 — 一次執行只清它改到的章節：文件快取資訊與重述放在獨立的 cut-commit，只刪字、不改事實；沒改到的章節不動。不設行數上限。
PR-TRUTH-06 — `frontend-spec` 的前置條件檢查專案 `CLAUDE.md` 有 `## Penpot` 標題，缺少就停下；Penpot 操作經驗寫在這個標題下。
PR-TRUTH-07 — `03`／`05` 的每個 `##`、`###` 標題帶 `（能力：X）`，X 是 `docs/capabilities/X.md` 的檔名主幹，多個以「、」分隔；跨全專案的章節標 `（能力：共用）`。`###` 沒有標記時繼承父 `##` 的能力標記；`共用` 不往下繼承。違反即報紅。
PR-TRUTH-08 — 被標題標到的 capability 檔有 `## 規格章節`，條目寫成 `` - `docs/03_architecture_design.md` <標題全文去掉標記> ``；檢查腳本驗證標題標記與這份清單雙向一致，任一方向缺漏即報紅。
PR-TRUTH-09 — capability 檔的承諾放在 `## Promises` 下，承諾行格式為 `<ID> — <行為>`，退役行以 `retired` 開頭並附理由；行首的 `- ` 可有可無。現有寫法的 capability 檔不需改動即可通過。
PR-TRUTH-10 — `03`／`05` 引用的承諾 ID 必須在某個 capability 檔有定義且未退役；違反即報紅，並標明「找不到」或「已退役」。ID 前綴由已定義的 ID 去掉尾端數字推導，不需設定檔。
PR-TRUTH-11 — `/to-spec` 的 Promise IDs 規則區分兩種改動：只改措辭沿用原 ID；意思改了（既有測試的任一斷言需要跟著改）就發新 ID，舊行改為 `retired：由 <新 ID> 取代`。
PR-TRUTH-12 — 檢查腳本每次執行，在輸出末尾列出所有 `（能力：共用）` 標題與總數；這份列表不影響通過與否。
PR-TRUTH-13 — `/setup-skills` Section G 只在目標專案有 `docs/capabilities/` 時提議；逐字複製 `check-truth-map.sh` 與 workflow；安裝報告列出現有紅燈項；不寫 baseline 檔，不動 branch protection。
PR-TRUTH-14 — `/setup-skills` 把 capability 檔形狀寫進目標專案的 `docs/agents/domain.md`；`to-architecture`、`frontend-spec`、`implement`、`bootstrap-truth` 從那裡讀，不各自重述。
PR-TRUTH-15 — `bootstrap-truth` 第 4 步照 `/setup-skills` Section G 安裝同一支檢查腳本，取代原本的雙向孤兒檢查描述。
PR-TRUTH-16 — 技能文字裡「孤兒章節報紅」一類的規則，改寫成「由 /setup-skills 安裝的檢查擋下」；不再宣稱沒有檢查在執行的規則。
PR-TRUTH-17 — 檢查腳本的測試留在本 repo，對 PR-TRUTH-03、07、08、10、12 各有一組紅、綠案例；`bash scripts/check.sh` 通過。
PR-TRUTH-18 — 技能文字、GLOSSARY、commit 訊息與 PR 內文不提及促成這次改動的參考專案，也不取它的內容當範例；範例一律用通用情境。
PR-TRUTH-19 — `audit-truth` 的發現分兩類：說法不同是語意矛盾；說法相同是文件快取資訊，文件↔程式碼、文件↔文件都算，正本保留、副本是發現。
PR-TRUTH-20 — retired：由 PR-TRUTH-31 取代
PR-TRUTH-21 — `audit-truth` 不改受稽核的文件；同一份文件的快取裁決合併成一張票，Done when 為只刪字、不改事實的 cut-commit，留的裁決也以 `Adjudicated` 條目記在關票 commit；整份都判留的文件不開票，只列入報告，下次會再問。
PR-TRUTH-22 — `bootstrap-truth` 派子代理套用 `audit-truth` 規則時只取矛盾材料；文件快取資訊由它自己的瘦身方案處理。
PR-TRUTH-23 — retired：由 PR-TRUTH-32 取代
PR-TRUTH-24 — 比對表只寫在暫存區，不進 repo，也不記裁決；裁決仍只記在票、commit 或宿主漂移帳本。
PR-TRUTH-25 — 指得出兩個來源的矛盾一律列為矛盾、進問卷，不得只留在備註；已立案的照舊略過並列入報告。
PR-TRUTH-26 — 問卷的每題矛盾列出本次掃描找到的所有位置；票的 Done when 涵蓋列出的每一處。
PR-TRUTH-27 — 報告逐份文件列出四種結果的數量與所有沒查的項目，並寫明掃一輪不代表沒有矛盾。
PR-TRUTH-28 — 比對規則只住 `audit-truth` 的 `CARDING.md`，製卡的子代理直接讀該檔，不靠主代理轉述。
PR-TRUTH-29 — `bootstrap-truth` 的矛盾掃描從本技能 base directory 的上一層讀 `audit-truth/SKILL.md`，並套用同一份 `CARDING.md`；不寫死本 repo 的路徑。
PR-TRUTH-30 — 現行文件裡「曾經如何」的敘述，若沒有矛盾的對照來源，`audit-truth` 只列入備註，不進問卷。
PR-TRUTH-31 — 文件快取資訊在問卷自成一節，排在矛盾之後，一份文件一題；題內逐條編號，附副本與正本的位置，推薦刪，使用者可以逐條挑出例外；混合列只刪可推導片段並換成指向正本的指標，判斷文字保留；`git log` 已有 `Adjudicated 留` 的條目略過不問。
PR-TRUTH-32 — `audit-truth` 的子代理把每條主張記進比對表，一列含主張引文、對照來源與引文、結果，不設主題鍵；結果是矛盾、文件快取資訊、一致、沒查四者之一，已立案的列改標已立案。受稽核文件的每個標題至少有一列，製卡才算完成。
PR-TRUTH-33 — ADR 記載自己所決定的數值時，該 ADR 是正本，不列為文件快取資訊；重述其他 ADR 或 capability 檔的內容仍是文件快取資訊；與程式碼或其他現行文件不同仍是矛盾。
PR-TRUTH-34 — 合併比對表時依對照來源排列，細到符號或承諾編號，不只到檔案；同一來源底下說法不同的列，先經反駁，站得住才列為矛盾。
PR-TRUTH-35 — 使用者直接執行且沒有指定範圍時，`audit-truth` 派子代理前先報文件數、總大小與預估 token，並等使用者選全掃、分批，或指定哪些文件掃兩次；選分批時這次只掃該批，其餘文件列入報告；已指定範圍或由其他技能派出時不問。
PR-TRUTH-36 — 預設每份文件掃一次；使用者指定掃兩次的文件，第二次由另一個子代理獨立比對，派工內容不含第一次的結果，兩份比對表再合併；報告寫明哪些文件掃了兩次。
PR-TRUTH-37 — 端點、指令、事件、資料格式與函式簽章的正本是架構合訂本，`audit-truth` 不列為文件快取資訊；其他文件重述契約、合訂本裡的欄位型別、預設值、版本號與承諾複述，仍是文件快取資訊。
PR-TRUTH-38 — `audit-truth` 派子代理前查所有分支的 `Adjudicated` 條目，不在目前歷史裡的先告訴使用者；這種裁決只當依據，只有目前歷史裡的 `Adjudicated 留` 能讓題目略過。
PR-TRUTH-39 — 任何未關閉的遠端票，完成條件已涵蓋某項發現時，該項就算已立案，不論票上有沒有 drift 字樣。
PR-TRUTH-40 — 問卷的矛盾題把建議「程式碼對」的排在最後，其他建議排在前面。
PR-TRUTH-41 — 矛盾的兩邊都是文件時，選項是以哪一個來源為準、都錯、不確定；票的 Done when 是每一處都改成該來源的說法。
PR-TRUTH-42 — 每份比對表檔案只有一張表，每列固定四欄，文件快取資訊的列也在同一張表；一列對到多個來源時仍只算一列。
PR-TRUTH-43 — 路由表與樣式 token 的正本是前端合訂本，`audit-truth` 不列為文件快取資訊；合訂本裡重述程式碼的元件目錄仍是文件快取資訊。
PR-TRUTH-44 — `audit-truth` 附 `check-table.py`，檢查比對表只有一張、每列四欄、結果合法、有引文且引文存在於 repo，並依對照來源排序；子代理交件前與主代理合併前都要跑到通過。
PR-TRUTH-45 — 子代理對指派範圍外的文件只記矛盾，不記文件快取資訊。
PR-TRUTH-46 — `bootstrap-truth` 的瘦身方案不刪文件自己擁有的事實：架構合訂本的契約、前端合訂本的路由表與樣式 token、ADR 自己決定的數值。
PR-TRUTH-47 — `to-architecture` 清章節時不刪架構合訂本擁有的契約，`frontend-spec` 清章節時不刪前端合訂本擁有的路由表與樣式 token。

## 驗證

- `bash tests/scripts/test-truth-map-check.sh`（CI 由 `tests/test-tooling.sh` [26] 跑）：PR-TRUTH-03、07、08、10、12，在 C.UTF-8 與 C 兩種 locale 下跑紅綠案例。
- `bash scripts/check.sh`：[13] 檢查模板檔案與引用、[14] capability 檔形狀只有一個家、[15]–[18] 各技能的措辭（PR-TRUTH-01、02、05、06、11、14、15、16）。
- `bash scripts/check.sh` [34]：`audit-truth`、`bootstrap-truth` 與兩份合訂本技能的措辭（PR-TRUTH-19～47）。
- `bash tests/scripts/test-audit-table-check.sh`（CI 由 `tests/test-tooling.sh` [42] 跑）：PR-TRUTH-42、44 的檢查腳本。
- PR-TRUTH-04、18 與技能在真實專案的執行行為沒有機械檢查。
