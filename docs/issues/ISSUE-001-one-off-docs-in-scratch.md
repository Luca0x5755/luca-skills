# 一次性文件集中放在不進 git 的 `.scratch/`

## Why
技能產出的報告與問卷讀完就該刪，現在卻寫在 repo 根目錄或目前目錄，沒有被 git 忽略；
`/git-commit` 又要求提交對話寫過的每個檔案，兩條規則相衝，一次性文件可能被提交進 repo。
這是從規則推得的風險，git 歷史裡沒有實際案例。

## Scope
- 移除 `.scratch/` 作為議題慣例的舊用途。先做，獨立 commit。
- `research`、`to-questionnaire`、`study-repo`、`salvage-branch` 的一次性文件改寫到 `.scratch/`。
- `/git-commit`、`CLAUDE.md`〈repo 內容的邊界〉與 `scripts/check.sh` 跟著對齊。

## Promises
PR-DOCS-23 — `/setup-skills` 不再把 `.scratch/` 認作本機議題慣例，`SKILL.md` 不提 `.scratch`；本 repo 根目錄的 `.gitignore` 沒有 `.scratch` 這一行。
PR-DOCS-24 — `/research`、`/to-questionnaire`、`/study-repo`、`/salvage-branch` 把一次性文件寫在目前 repo 或 worktree 根目錄的 `.scratch/` 下，檔名與資料夾名不變；`/study-repo` 的流程圖與截圖和報告放在一起。
PR-DOCS-25 — 這四個技能寫入前，確保 `.scratch/.gitignore` 存在且內容為 `*`；不修改目標專案根目錄的 `.gitignore`。
PR-DOCS-26 — 照 PR-DOCS-25 建立 `.scratch/` 後，`git status` 不列出其中任何檔案，不帶 `-f` 的 `git add <路徑>` 被 git 拒絕。
PR-DOCS-27 — 這四個技能回報時，給出文件路徑與只刪該次產出的清除指令，不自動刪除、不提議刪掉整個 `.scratch/`；並提醒移除 worktree 會一併刪掉其中的文件。
PR-DOCS-28 — `/git-commit` 不提交被 git 忽略的檔案，也不用 `git add -f` 加入。
PR-DOCS-29 — `/research` 寫明下載資料與分析腳本的 scratch 目錄在 repo 之外，與 `.scratch/` 不是同一處。
PR-DOCS-30 — `check.sh` 新增一項檢查，下列任一不成立即報紅：四個技能都寫到 `.scratch/`、都有 PR-DOCS-25 的步驟、舊的寫入路徑不殘留、`setup-skills/SKILL.md` 不提 `.scratch`。

## Terms
**一次性文件**：
技能產出、給使用者讀完或用完就刪、不進 git 的文件，例如研究報告、問卷、學習報告、設計回收的種子文件。放在 `.scratch/`，由使用者自己刪。
_Avoid_: **現行文件**、**歷史文件**（那兩類是持久文件）、**本機議題**（會提交，做完才刪）、交接文件（讀者是下一個代理，放系統暫存目錄）、研究的原始資料（放 repo 外）

## Out of scope
- `/handoff`：刻意寫在系統暫存目錄，沒有誤提交的問題。
- `/audit-truth` 的問卷：已明訂寫在 scratchpad。
- 搬移舊位置上既有的報告，或舊專案 `.scratch/` 裡的議題。
- 自動清理：技能無法判斷使用者讀完了沒。
- 文件退場機制的其他缺口（退役 ID 引用、畢業帳本、能力移除、draft 淘汰）。

## Decisions
- 放在專案內、git 看不到的資料夾。否決：系統暫存目錄（使用者要在專案內找得到）。
- 先清掉 `.scratch/` 的舊用途，再拿它當一次性文件資料夾。否決：另立 `AI_TEMP/`、保留舊相容說明。代價：仍把議題放在 `.scratch/` 的舊專案，重跑 `/setup-skills` 時不再被認得。
- 資料夾內的 `.gitignore` 忽略自己。否決：改各專案根目錄的 `.gitignore`（會動到目標專案的共用檔案）。
- 四個技能一起改。否決：只改兩個 core 技能（同類文件會有兩種放法）。
- 在 worktree 執行就寫在該 worktree，只加提醒。否決：一律寫回主工作目錄（多一段路徑判斷，也寫到工作範圍外）。被忽略的檔案不會擋下 `git worktree remove`，所以要提醒。
- 研究的原始資料留在 repo 外。否決：一起放進 `.scratch/`（可能很大，也可能含第三方程式碼，會被專案工具掃到）。

## Open questions
無。
