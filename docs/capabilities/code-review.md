# 審查與收尾

所有票做完後、開 PR 前，`/code-review` 對整條分支審一次，沿 Standards、Spec、Reuse、Bug 四條軸平行進行。手動流程由使用者啟動，`/run-queue` 與 `/implement-spec` 自己跑。本檔也收子代理沒回報時的處理、`/retro` 的提案門檻，以及 `check.sh` 對發佈清單與路由器的比對。
服務對象是維護這套技能的人，與用這些技能建置、審查分支的開發者。
本檔保留已發佈規格的 promise ID；只改措辭沿用原 ID，意思改了就換新 ID。

## Promises

PR-REVIEW-01 — `/implement` 不執行 `/code-review`；同一規格沒有未完成的票時，下一步報 `/code-review` 並附分支起點，還有票時照舊報 `/implement`。
PR-REVIEW-02 — 手動流程的順序是 `/implement` 做完所有票 → `/code-review` → `/branch-cleanup` → `/git-pr`；`/ask-luca`、`README.md` 與 `flow.svg` 的說法一致。
PR-REVIEW-03 — `/run-queue` 不逐票審查；佇列收尾時（含有擱置票的情況），在開 PR 前對整條分支審一次。
PR-REVIEW-04 — `/run-queue` 審出的問題派一個子代理修；修完檢查仍未過就開草稿 PR，並在〈未驗證〉寫明哪一項沒過。不採納的發現附理由，列在 PR 內文。
PR-REVIEW-05 — `/code-review` 的 Spec 軸先從 git 歷史取回這段範圍內刪掉的票與規格，再逐條核對；取不回來就在報告寫明。
PR-REVIEW-06 — `/code-review` 有第四條軸 Bug，找 diff 造成的邏輯錯誤與安全問題，與其他三軸平行執行。
PR-REVIEW-07 — Bug 軸的發現附上能重現的指令或失敗的測試，才能列為必修；重現不了的標「疑似」，不列必修。
PR-REVIEW-08 — TOCTOU 與資源洩漏歸 Bug 軸，維持必修，不要求重現；發現要指出程式碼位置並說明怎麼出事。
PR-REVIEW-09 — `/run-queue` 的子代理結束卻沒有回報，或回報缺必要內容，算失敗一輪，計入該票的重試上限。
PR-REVIEW-10 — `/implement-spec` 的子代理發生同樣情況時，照現有失敗規則處理：保留成果、回報、問使用者。
PR-REVIEW-11 — `/retro` 只提出半年後仍成立、而且會改變代理做法的教訓；提議新檢查時，附上它抓得到當初那個錯誤的證明。
PR-REVIEW-12 — `plugin.json` 的 `skills` 列入非 core 技能時，`check.sh` [4] 報紅。
PR-REVIEW-13 — 技能名稱只以另一個較長名稱的前綴出現時（如只有 `/implement-spec`、沒有 `/implement`），`check.sh` [6] 與 [9] 報紅。
PR-REVIEW-14 — `tests/test-tooling.sh` 有測試在副本裡植入 PR-REVIEW-12、13 的錯誤，並斷言 `check.sh` 報紅。
PR-REVIEW-15 — `check.sh` 檢查 PR-REVIEW-01、03～11 在對應技能裡的標記句。

## 驗證

- `bash tests/scripts/test-check.sh`（`tests/test-tooling.sh` [43]）：PR-REVIEW-12～14，以及 PR-REVIEW-15 的兩個紅燈案例。
- `bash scripts/check.sh` [42]：PR-REVIEW-01、03～11 只擋標記句，語意靠 review。
- PR-REVIEW-02 的圖文一致沒有機械檢查；代理照不照做也沒有。
