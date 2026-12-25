# 審查移到開 PR 前，並加上 Bug 軸

Blocked by: none

## Why

`/code-review` 每張票跑一次，每次三個子代理，太重，也看不到票與票之間的問題。同時沒有一條軸負責找一般的邏輯錯誤與安全問題。另外，子代理沒回報時沒有規則，`/retro` 的提案沒有門檻，`check.sh` 有檢查會放過錯誤。

## Scope

- 審查時機：`implement`、`run-queue`、`ask-luca`、`README.md`、`assets/flow.svg`
- 審查內容：`code-review`
- 子代理沒回報：`run-queue`、`implement-spec`
- 提案門檻：`retro`
- 檢查漏洞：`scripts/check.sh` 與 `tests/`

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

## Out of scope

- `/run-queue` 的刪票規則：審查搬走後，票消失就等於做完，不必改。
- `/implement-spec` 的審查時機：本來就是整合後審一次。
- 子代理逾時：跑得久不代表卡住，誤殺更糟。
- app 啟動紀錄：等內建的 `/run-skill-generator` 在真實專案試過再談。
- `marketplace.json` 檢查、子代理共用守則、改動前後對照：沒有對應的實際問題。

## Decisions

- 手動流程由使用者啟動審查。否決放進 `/git-pr`：另外兩條流程也照它開 PR，會重複審。否決最後一張票自動審：所有票的修正會擠進那張票的 context。
- 加 Bug 軸，不改用「只收能重現的發現」取代整個審查：風格與重複造輪子的發現本來就無法用執行證明。
- 接受問題較晚發現；每張票仍跑 TDD、完整測試，並逐條核對 Done when。
- 不寫 ADR：以上都容易改回來。

## Open questions

- `/run-queue` 做完所有票、還沒審查就中斷時，重新執行會因為沒有票而停下。此時沒有 PR，使用者看得出來，可自行跑 `/code-review`。是否要自動接續，等真的遇到再決定。不阻擋本規格。
- Bug 軸能多抓多少問題沒有量過。可拿幾個已知 bug 的舊 commit 試跑。不阻擋本規格。
