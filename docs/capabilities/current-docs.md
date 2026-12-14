# 現行文件

持久文件分成現行文件與歷史文件兩類；`/setup-skills` 把分類範本寫進目標專案的 `docs/agents/domain.md`，寫現行文件的技能從那裡讀。範本是指引，不由 CI 強制，也不強迫既有文件遷移。服務對象是維護這套技能的人，與使用這些技能的專案維護者。
本檔保留已發佈規格的 promise ID；修改行為時沿用原 ID。

## Promises

PR-DOCS-01 — 持久文件分成現行文件與歷史文件兩類，每份只屬一類；分類範本是 `skills/core/setup-skills/docs-classification.md`。
PR-DOCS-02 — 現行文件不寫的內容，以 `skills/core/setup-skills/docs-classification.md` 為準。
PR-DOCS-03 — `/setup-skills` 每次執行都把範本原封不動寫成 `docs/agents/domain.md` 的一個小節；重跑時內容不同，就顯示差異並提議更新。
PR-DOCS-04 — setup-skills 以外的技能重述範本內容時，`check.sh` 報紅。
PR-DOCS-05 — retired：分類不由 CI 檢查強制。
PR-DOCS-06 — retired：分類不由 CI 檢查強制。
PR-DOCS-07 — retired：分類不由 CI 檢查強制。
PR-DOCS-08 — retired：`/setup-skills` 不安裝現行文件的 CI 檢查。
PR-DOCS-09 — retired：`/setup-skills` 不強迫既有文件遷移。
PR-DOCS-10 — retired：由 PR-DOCS-14 取代。
PR-DOCS-11 — retired：分類不由 CI 檢查強制。
PR-DOCS-12 — retired：本 repo 不安裝現行文件的 CI 檢查。
PR-DOCS-13 — `bash scripts/check.sh` 通過。
PR-DOCS-14 — `check.sh` 檢查：範本存在且內容完整；setup-skills 的 `SKILL.md` 在同一行把範本寫進 `docs/agents/domain.md`；`SKILL.md` 仍不超過 150 行；本 repo 的 `docs/agents/domain.md` 帶有範本全文。
PR-DOCS-15 — `/grill-with-docs` 在訪談結束時，只把「現在的程式已經讓定義成立」的詞寫進 `GLOSSARY.md`。定義要等實作才成立的詞，包括新詞，以及已經存在但要改意思的詞，都不寫進 GLOSSARY，改由規格的 `## Terms` 承接。
PR-DOCS-16 — `/grill-with-docs` 結束時，如果還有未成立的詞，或沒過 ADR 門檻的決定，下一步一律報 `/to-spec`，不報 `/implement`。
PR-DOCS-17 — `/to-spec` 的規格格式有一個可省略的 `## Terms` 小節，每條寫成 GLOSSARY 詞條的格式（詞、定義、`_Avoid_`）。沒有未成立的詞時省略。
PR-DOCS-18 — `/implement` 把規格 `## Terms` 中「這張票讓它成立」的詞條寫進 `GLOSSARY.md`，和程式放在同一個 commit。
PR-DOCS-19 — `/implement`、`/implement-spec`、`/run-queue` 刪除規格前，先檢查它 `## Terms` 的每一條都已經在 `GLOSSARY.md`。缺任何一條就保留規格，並回報未完成。
PR-DOCS-20 — `/grill-with-docs` 在訪談結束時一次做完三件事：總結、寫入已成立的內容並 commit、報下一步。不另外等使用者確認。總結最後註明「直接執行下一步就等於確認，有異議直接回覆」。這是只在 `/grill-with-docs` 內生效的覆寫，`/grilling` 的「確認前不動手」不變。
PR-DOCS-21 — `check.sh` [41] 用 grep 檢查 PR-DOCS-15～20、22 的標記句在對應技能裡；`CLAUDE.md` 的 check 編號清單引用 [41]。
PR-DOCS-22 — `/domain-modeling` 只把現在的程式已經讓定義成立的詞 inline 寫進 `GLOSSARY.md`；未成立的詞放在規格的 `## Terms`，跟著讓它成立的改動寫入。

## 驗證

- `bash scripts/check.sh` [30]：PR-DOCS-04、14；PR-DOCS-01、02 只擋關鍵字與標記句，語意靠 review。`SKILL.md` 的 150 行上限由 [14] 擋。
- `bash scripts/check.sh` [41]：PR-DOCS-21；PR-DOCS-15～20、22 只擋標記句，語意靠 review。
- `bash scripts/check.sh` 整體通過：PR-DOCS-13。
- PR-DOCS-03 是技能執行期行為，沒有機械檢查。
