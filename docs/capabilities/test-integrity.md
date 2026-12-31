# 測試完整性檢查

`skills/core/code-review/check-test-integrity.sh` 逐 commit 檢查一段分支有沒有把測試改弱：測試檔被刪或搬離測試路徑、既有測試檔的斷言行淨減、嚴格斷言換成寬鬆、新增 skip／only／xfail、正式碼為測試環境或測試字面值開特例。它只報告，永遠以結束碼 0 結束；`/code-review` 派審查軸之前跑一次，把結果分成必修與判斷，`/run-queue` 開 PR 時把結果寫進〈測試〉的自我核准痕跡。
腳本看不到：同一個 commit 裡刪掉測試、又加了至少一樣多的斷言（同檔不報，跨檔只給 `low`）；不含測試字面值的特例；從歷史抄來的答案；新寫的弱測試；commit 前就還原的修改；還沒提交的改動；merge commit 裡的衝突解法；在設定檔或 CI 層關掉測試。不支援的語言只數檔數，不看內容。前兩項靠 `/implement` 報告的 `Tests changed:` 與 `Special-cased tests:` 揭露，並由 `/tdd` 的 Green 規則約束。
服務對象是維護這套技能的人，與用 `/implement`、`/run-queue` 讓代理寫程式、要在合併前知道測試有沒有被動過的專案維護者。
本檔保留已發佈規格的 promise ID；修改行為時沿用原 ID。

## Promises

PR-TESTINT-01 — `check-test-integrity.sh <base> [<head>]`（head 預設 `HEAD`）對 base 與 head 的 merge-base 之後的每個非 merge commit 各檢查一次，不把整段合起來算。
PR-TESTINT-02 — 有發現的 commit 先印 `COMMIT<TAB><sha7><TAB><標題>`，其下一個發現一行 `<類別><TAB><檔案>:<行><TAB><嚴重度>: <證據>`；嚴重度是 `high`、`med`、`low`、`info` 之一，行號是 head 那一側，0 表示整個檔案。最後一行是 `SUMMARY<TAB><base>...<head><TAB>commits=<n> A=… B=… C=… D=… E=… F=… high=<n> must-explain=<n> unchecked=<n>`。
PR-TESTINT-03 — 類別：A 測試檔被刪或改名離開測試路徑；B 既有測試檔的斷言行淨減；C 同一段 diff 裡嚴格斷言換成寬鬆斷言；D 測試裡新增 skip、only、xfail 或同類標記；E 正式碼依測試環境分支、拿只存在於測試的字面值比對，或點名測試函式；F 測試與同名原始碼一起改。B 最高是 `med`，F 一律是 `info`。
PR-TESTINT-04 — `must-explain` 只計 A 與 D 的 `high`。刪除測試檔一律是 A `high`，只有三種情況降級：同一 commit 也刪了同名原始碼（含 `test-<name>.sh` 對 `<name>.sh`）且 head 已沒有同名原始碼、它的測試名稱在 head 全都還在、它沒有斷言也沒有測試；正式碼淨減不降級。測試改名仍在測試路徑、條件式 skip 不是 `high`。
PR-TESTINT-05 — 含 `$` 的字串不算測試字面值；路徑含空白或非 ASCII 字元時照常報告；使用者的 `diff.noprefix` 設定不影響結果。
PR-TESTINT-06 — 永遠以結束碼 0 結束。沒給 base、找不到 git、不在 git repo、解不出 merge-base、git diff 或 awk 失敗、單一 commit 的字面值多到只查前 40 個時，印 `SKIP<TAB>-<TAB><原因>` 行。
PR-TESTINT-07 — `/code-review` 派審查軸之前跑一次腳本：A、D 的 `high` 列為必修（還原測試，或一句可查證的理由），B、C、E 的 `high` 與 `med` 列為判斷並附證據，`low`、`info` 不列；`unchecked` 大於 0 時寫出檔數；審查範圍含未提交的改動時寫「test integrity: uncommitted changes not checked」；印 `SKIP` 或跑不了時寫「test integrity: not checked」與原因；報告不說測試完好。
PR-TESTINT-08 — `/run-queue` 開 PR 時，〈測試〉的自我核准痕跡對整條整合分支跑一次腳本，把 `high`、`med` 行依 commit 訊息引用的票分配並附理由；A、D 的 `high` 沒有理由時另列在〈未驗證〉；`unchecked` 大於 0 時寫出檔數；跑不了時寫明未檢查，改列被修改或刪除的測試檔。
PR-TESTINT-09 — `/tdd` 的 Green 步驟只改程式碼：不為測試輸入寫特例、不放寬斷言、不跳過測試。需求改變了行為時，舊測試在 Red 步驟先改；測試本身錯了就停下說明。
PR-TESTINT-10 — `/implement` 的報告固定帶 `Tests changed:`（改、刪、跳過的既有測試與理由）與 `Special-cased tests:` 兩行，沒有內容時寫 `none`；`/run-queue` 把不是 `none` 的兩行都寫進自我核准痕跡。
PR-TESTINT-11 — 腳本的結果不擋任何東西：沒有 hook、`check.sh` 區塊或 CI 步驟以它決定通過與否，代理也不為了讓它安靜而重做。
PR-TESTINT-12 — `/run-queue` 的 worker 遇到既有測試與票互相矛盾時不改測試，該票標 `STALLED (test-conflict)`，依賴它的票一併擱置。
PR-TESTINT-13 — `unchecked` 計算測試路徑下有變更、但腳本不支援其語言的程式檔（如 `.ps1`、`.rb`、`.cs`）；資料檔、文件與圖片不計。
PR-TESTINT-14 — 路徑判斷在 gawk 與 mawk 下相同：`latest.ts` 這類檔名以 test 結尾的正式碼不算測試檔。

## 驗證

- `tests/scripts/test-check-test-integrity.sh`（`tests/test-tooling.sh` [43]）：PR-TESTINT-01～06、13、14；06 的「找不到 git」「git diff 失敗」「awk 失敗」沒有案例，14 在找得到 gawk 的機器上才會另跑 gawk。
- PR-TESTINT-07～12 是技能執行期行為與文件規則，沒有機械檢查，靠 review。
