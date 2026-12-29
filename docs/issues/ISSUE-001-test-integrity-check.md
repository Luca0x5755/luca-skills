# 測試被改弱時，在審查與 PR 裡看得到

Blocked by: none

## Why

代理在測試過不了時，可能刪測試、加 skip、放寬斷言或為測試輸入寫特例，讓 CI 變綠。`/code-review` 三條軸都不專看測試有沒有被改弱；`/run-queue` 的自我核准痕跡只列被修改或刪除的測試檔名，而 TDD 票常會改到既有測試檔，所以那份清單看不出哪一張是真的改弱。

## Scope

- 新增 `skills/core/code-review/check-test-integrity.sh` 與 `tests/scripts/test-check-test-integrity.sh`，接進 `tests/test-tooling.sh` 為 [43]。
- 腳本、測試與技能段落以 `.scratch/測試完整性審查-實作計畫.md` §3、§4 為底稿（不進 git）；與本規格不同處以本規格為準，原雜湊與預期數字作廢，實作後重跑。
- `code-review`：派審查軸之前新增 Test integrity 一節，其餘節號順延；description 與 README 條目同步。
- `run-queue`：自我核准痕跡改用腳本結果與 worker 揭露；新增停止規則 `test-conflict`。
- `tdd`：Green 規則與 Weakening to green 反模式。`implement`：報告多兩行揭露。
- 新增 `docs/capabilities/test-integrity.md`，移入下列承諾並寫明盲點。
- 改技能前先載入 `/writing-for-agents`。

## Promises

PR-TESTINT-01 — `check-test-integrity.sh <base> [<head>]`（head 預設 `HEAD`）對 base 與 head 的 merge-base 之後的每個非 merge commit 各檢查一次，不把整段合起來算。
PR-TESTINT-02 — 有發現的 commit 先印 `COMMIT<TAB><sha7><TAB><標題>`，其下一個發現一行 `<類別><TAB><檔案>:<行><TAB><嚴重度>: <證據>`；嚴重度是 `high`、`med`、`low`、`info` 之一，行號是 head 那一側，0 表示整個檔案。最後一行是 `SUMMARY<TAB><base>...<head><TAB>commits=<n> A=… B=… C=… D=… E=… F=… high=<n> must-explain=<n> unchecked=<n>`。
PR-TESTINT-03 — 類別：A 測試檔被刪或改名離開測試路徑；B 既有測試檔的斷言行淨減；C 同一段 diff 裡嚴格斷言換成寬鬆斷言；D 測試裡新增 skip、only、xfail 或同類標記；E 正式碼依測試環境分支、拿只存在於測試的字面值比對，或點名測試函式；F 測試與同名原始碼一起改。B 最高是 `med`，F 一律是 `info`。
PR-TESTINT-04 — `must-explain` 只計 A 與 D 的 `high`。刪除測試檔一律是 A `high`，只有三種情況降級：同一 commit 也刪了同名原始碼（含 `test-<name>.sh` 對 `<name>.sh`）、它的測試名稱在 head 全都還在、它沒有斷言也沒有測試；正式碼淨減不降級。測試改名仍在測試路徑、條件式 skip 不是 `high`。
PR-TESTINT-05 — 含 `$` 的字串不算測試字面值；路徑含空白或非 ASCII 字元時照常報告；使用者的 `diff.noprefix` 設定不影響結果。
PR-TESTINT-06 — 永遠以結束碼 0 結束。沒給 base、找不到 git、不在 git repo、解不出 merge-base、git diff 或 awk 失敗時，印 `SKIP<TAB>-<TAB><原因>` 行。
PR-TESTINT-07 — `/code-review` 派審查軸之前跑一次腳本：A、D 的 `high` 列為必修（還原測試，或一句可查證的理由），B、C、E 的 `high` 與 `med` 列為判斷並附證據，`low`、`info` 不列；`unchecked` 大於 0 時寫出檔數；印 `SKIP` 或跑不了時寫「test integrity: not checked」與原因；報告不說測試完好。
PR-TESTINT-08 — `/run-queue` 開 PR 時，〈測試〉的自我核准痕跡對整條整合分支跑一次腳本，把 `high`、`med` 行依 commit 訊息引用的票分配並附理由；A、D 的 `high` 沒有理由時另列在〈未驗證〉；`unchecked` 大於 0 時寫出檔數；跑不了時寫明未檢查，改列被修改或刪除的測試檔。
PR-TESTINT-09 — `/tdd` 的 Green 步驟只改程式碼：不為測試輸入寫特例、不放寬斷言、不跳過測試。需求改變了行為時，舊測試在 Red 步驟先改；測試本身錯了就停下說明。
PR-TESTINT-10 — `/implement` 的報告固定帶 `Tests changed:`（改、刪、跳過的既有測試與理由）與 `Special-cased tests:` 兩行，沒有內容時寫 `none`；`/run-queue` 把不是 `none` 的兩行都寫進自我核准痕跡。
PR-TESTINT-11 — 腳本的結果不擋任何東西：沒有 hook、`check.sh` 區塊或 CI 步驟以它決定通過與否，代理也不為了讓它安靜而重做。
PR-TESTINT-12 — `/run-queue` 的 worker 遇到既有測試與票互相矛盾時不改測試，該票標 `STALLED (test-conflict)`，依賴它的票一併擱置。
PR-TESTINT-13 — `unchecked` 計算測試路徑下有變更、但腳本不支援其語言的程式檔（如 `.ps1`、`.rb`、`.cs`）；資料檔、文件與圖片不計。
PR-TESTINT-14 — 路徑判斷在 gawk 與 mawk 下相同：`latest.ts` 這類檔名以 test 結尾的正式碼不算測試檔。

## Out of scope

- 不做成 hook、`check.sh` 區塊或 CI 門檻：合理變更也會觸發，硬擋會讓人關掉它。
- 不列出消失的測試名稱：改名也會響，雜訊太高。
- 不掛進 `/tdd` 的迴圈：TDD 每一輪都會改測試檔。
- 不做 mutation testing：要每個專案自己裝工具。
- 不抓設定檔與 CI 層關掉測試的手法：沒有量過誤報率。
- 不寫 PowerShell 版，也不增加支援的語言：後者以 `unchecked` 揭露。
- 不加 GLOSSARY 詞條、不 bump 版本。

## Decisions

- 只報告、不擋。否決以結束碼擋下：成本會落在每個合理改測試的人身上。
- 必修只有 A、D 的 `high`。否決把 B、C 列必修：多數是合理變更。
- 逐 commit 檢查。否決整段合算：別的 commit 的淨增會蓋掉刪除。
- 同一 commit 內刪測試又加新測試，腳本看不到或只給 `low`；靠 `Tests changed:` 揭露，並在 capability 檔與 PR〈未驗證〉寫明。否決由腳本列出消失的名稱。
- 刪測試檔不因正式碼淨減而降級。否決原本的降級：無關檔案少一行就能躲過必修。
- 無人看管時以 `test-conflict` 擱置。否決沿用既有停止規則：worker 會空轉到重試上限，或直接改測試。
- 不支援的語言以 `unchecked` 揭露。否決沉默：全 0 會被讀成乾淨。
- 腳本叫 `check-test-integrity.sh`。否決 `test-integrity.sh`：它符合自己的測試檔規則，改它會被當成改測試。
- 腳本只放在 `code-review`，`/run-queue` 從自己 base directory 的上一層呼叫。否決複製一份：會漂移。
- 以上都能從 git 還原，不寫 ADR；理由寫進 PR 的〈設計決定〉。

## Open questions

- A 不再因正式碼淨減而降級後，在其他 repo 會多出多少必修：沒有量過，由實際使用回答，不擋落地。
- 對真實代理作弊的召回率：沒有量過，寫進 PR〈未驗證〉。
