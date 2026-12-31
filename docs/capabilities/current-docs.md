# 現行文件

持久文件分成現行文件與歷史文件兩類；`/setup-skills` 把分類範本寫進目標專案的 `docs/agents/domain.md`，寫現行文件的技能從那裡讀。範本是指引，不由 CI 強制，也不強迫既有文件遷移。兩類之外的一次性文件（報告、問卷）集中放在不進 git 的 `.scratch/`。服務對象是維護這套技能的人，與使用這些技能的專案維護者。
本檔保留已發佈規格的 promise ID；修改行為時沿用原 ID。

## Promises

PR-DOCS-01 — 持久文件分成現行文件與歷史文件兩類，每份只屬一類；分類範本是 `skills/core/setup-skills/docs-classification.md`。
PR-DOCS-02 — 現行文件不寫的內容，以 `skills/core/setup-skills/docs-classification.md` 為準。
PR-DOCS-03 — `/setup-skills` 每次執行都把範本原封不動寫成 `docs/agents/domain.md` 的一個小節；重跑時內容不同，就顯示差異並提議更新。
PR-DOCS-04 — retired：重述範本不再由機器檢查。
PR-DOCS-05 — retired：分類不由 CI 檢查強制。
PR-DOCS-06 — retired：分類不由 CI 檢查強制。
PR-DOCS-07 — retired：分類不由 CI 檢查強制。
PR-DOCS-08 — retired：`/setup-skills` 不安裝現行文件的 CI 檢查。
PR-DOCS-09 — retired：`/setup-skills` 不強迫既有文件遷移。
PR-DOCS-10 — retired：由 PR-DOCS-14 取代。
PR-DOCS-11 — retired：分類不由 CI 檢查強制。
PR-DOCS-12 — retired：本 repo 不安裝現行文件的 CI 檢查。
PR-DOCS-13 — `bash scripts/check.sh` 通過。
PR-DOCS-14 — retired：由 PR-DOCS-31 取代；行數上限不再由機器檢查。
PR-DOCS-15 — `/grill-with-docs` 在訪談結束時，只把「現在的程式已經讓定義成立」的詞寫進 `GLOSSARY.md`。定義要等實作才成立的詞，包括新詞，以及已經存在但要改意思的詞，都不寫進 GLOSSARY，改由規格的 `## Terms` 承接。
PR-DOCS-16 — retired：由 PR-DOCS-35 取代。
PR-DOCS-17 — `/to-spec` 的規格格式有一個可省略的 `## Terms` 小節，每條寫成 GLOSSARY 詞條的格式（詞、定義、`_Avoid_`）。沒有未成立的詞時省略。
PR-DOCS-18 — `/implement` 把規格 `## Terms` 中「這張票讓它成立」的詞條寫進 `GLOSSARY.md`，和程式放在同一個 commit。
PR-DOCS-19 — `/implement`、`/implement-spec`、`/run-queue` 刪除規格前，先檢查它 `## Terms` 的每一條都已經在 `GLOSSARY.md`。缺任何一條就保留規格，並回報未完成。
PR-DOCS-20 — `/grill-with-docs` 在訪談結束時一次做完三件事：總結、寫入已成立的內容並 commit、報下一步。不另外等使用者確認。總結最後註明「直接執行下一步就等於確認，有異議直接回覆」。這是只在 `/grill-with-docs` 內生效的覆寫，`/grilling` 的「確認前不動手」不變。
PR-DOCS-21 — retired：標記句不再由機器檢查。
PR-DOCS-22 — `/domain-modeling` 只把現在的程式已經讓定義成立的詞 inline 寫進 `GLOSSARY.md`；未成立的詞放在規格的 `## Terms`，跟著讓它成立的改動寫入。
PR-DOCS-23 — `/setup-skills` 只認 `docs/issues/` 為本機議題慣例，`SKILL.md` 不提 `.scratch`；本 repo 根目錄的 `.gitignore` 沒有 `.scratch` 這一行。
PR-DOCS-24 — `/research`、`/to-questionnaire`、`/study-repo`、`/salvage-branch`、`/deep-dive` 把一次性文件寫在目前 repo 或 worktree 根目錄的 `.scratch/` 下；`/study-repo` 的流程圖與截圖和報告放在一起。
PR-DOCS-25 — PR-DOCS-24 列的技能寫入前，確保 `.scratch/.gitignore` 存在且內容為 `*`；不修改目標專案根目錄的 `.gitignore`。
PR-DOCS-26 — 照 PR-DOCS-25 建立 `.scratch/` 後，`git status` 不列出其中任何檔案，不帶 `-f` 的 `git add <路徑>` 被 git 拒絕。
PR-DOCS-27 — PR-DOCS-24 列的技能回報時，給出文件路徑與只刪該次產出的清除指令，不自動刪除、不提議刪掉整個 `.scratch/`；並提醒移除 worktree 會一併刪掉其中的文件。
PR-DOCS-28 — `/git-commit` 不提交被 git 忽略的檔案，也不用 `git add -f` 加入。
PR-DOCS-29 — `/research` 寫明下載資料與分析腳本的 scratch 目錄在 repo 之外，與 `.scratch/` 不是同一處。
PR-DOCS-30 — retired：一次性文件的路徑不再由機器檢查。
PR-DOCS-31 — `check.sh` 的 [30]、[37] 只檢查複本等於正本：`docs/agents/domain.md` 帶有分類範本與 capability 檔形狀的全文，`docs/agents/issue-tracker.md` 帶有分流判準範本的全文。
PR-DOCS-32 — draft 的畢業判準以 `CLAUDE.md`〈新增技能〉為準，不以天數為條件；`README.md` 只留一句摘要，兩者說法一致。
PR-DOCS-33 — draft 的畢業證據寫在畢業 PR 內文；repo 裡沒有畢業帳本。
PR-DOCS-34 — `CLAUDE.md` 寫明觸發評測只用於模型觸發的技能、是訊號不是門檻、不能頂替真實觸發；所列指令帶 `--ablation none`、`--no-publish` 與 `--model`。
PR-DOCS-35 — `/grill-with-docs` 結束時，如果還有未成立的詞、沒過 ADR 門檻的決定，或還沒查到的事實，下一步一律報 `/to-spec`，不報 `/implement`；還沒查到的事實寫進規格的 `## Open questions`。

## 驗證

- `bash scripts/check.sh` [30]、[37]：PR-DOCS-31。
- `bash scripts/check.sh` 整體通過：PR-DOCS-13。
- PR-DOCS-01～03、15、17～20、22～25、27～29、32～35 是文件規則與技能執行期行為，沒有機械檢查，靠 review。
- PR-DOCS-26 是 git 本身的行為，沒有常駐測試。
