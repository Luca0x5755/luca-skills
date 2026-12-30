# `/to-spec` 發佈前先問會改變承諾的問題

Blocked by: none

## Why

`/to-spec` 讓模型自己判定未決問題擋不擋動工。試跑時，模型把使用者從沒表態、答案又會改變承諾的問題都判成「不擋」，使用者接著執行下一步，就等於核可了一份有洞的規格。過去的確認紀錄也顯示，帶來實質修改的是具體問題，不是「能否發佈」這句話。

## Scope

- `/to-spec` 發佈前的提問，以及發佈後的收尾。
- `GLOSSARY.md` 的「發佈」。
- 合併前的試跑：3 個虛構案例，新版各跑 2 次，結果寫進 PR #160 的測試小節。
  - 沒有必問的問題：不提問，直接提交，收尾只報一個下一步。
  - 有 1 到 3 題：先提問，還沒寫檔。
  - 超過 3 題：不寫檔，下一步報 `/grill-with-docs`。

## Promises

落地時移入 `docs/capabilities/issue-tracker.md`。

- PR-TRACKER-24 — retired：由 PR-TRACKER-29 取代
- PR-TRACKER-25 — retired：由 PR-TRACKER-30 取代
- PR-TRACKER-27 — retired：由 PR-TRACKER-31 取代
- PR-TRACKER-29 — `/to-spec` 發佈後的回報只有四項：規格位置、需要使用者判斷的事（沒有就省略）、一個附觸發原因的下一步，以及一句「執行下一步就代表確認，要改直接回覆」。PR-TRACKER-18 要求的成功指標提醒與參數不可用的回報不受此限。
- PR-TRACKER-30 — `/to-spec` 發佈後的下一步只報第一個符合的：多 session 且技術棧、資料模型或 API 契約還不在真相層 → `/to-architecture`；有 UI → `/frontend-spec`；多 session → `/to-tickets`；其餘 → `/implement`。
- PR-TRACKER-31 — 本機規格的 commit 不算核可；使用者對它執行下一個技能才算。`/implement-spec` 把使用者對該規格的叫用視為核可證據。
- PR-TRACKER-32 — 一個問題的答案會新增、修改或刪掉一條承諾，而使用者還沒表態，就是必問的問題。`/to-spec` 有 1 到 3 題必問時，先編號提問並各附建議答案，得到回覆後才發佈；使用者回「好」就採用全部建議。沒有必問的問題時直接發佈，不提問。
- PR-TRACKER-33 — 必問的問題超過 3 題時，`/to-spec` 不寫規格，列出這些問題，下一步報 `/grill-with-docs`。
- PR-TRACKER-34 — 使用者說過之後再決定的問題，`/to-spec` 不再問，列進 `## Open questions`。從對話推論出來、已寫成承諾的內容也不提問，列在收尾的「需要使用者判斷的事」。
- PR-TRACKER-35 — 遠端規格的必問問題與草稿一起提出，不另外多一輪。

## Terms

**發佈**：
規格或票正式放進議題追蹤器的那一步。**遠端議題**是建立議題；本機追蹤器上是寫入檔案**並 commit** — 未 commit 的規格或票仍是草稿，`/run-queue` 不會開工。票與遠端的規格先經使用者核可才發佈；本機的規格發佈時還沒核可，使用者執行下一個技能才算。
_Avoid_: 寫入（寫了沒 commit 不算發佈）、推送（發佈不 push，push 歸 `/git-pr`）、核可（本機規格的發佈不代表核可）

## Out of scope

- 在規格檔加「已核可」欄位：不會多抓到錯誤，還要維護。
- `/to-tickets`、`/to-architecture`、`/run-queue`、`/implement-spec`：PR #160 已改好的部分不再動。
- 本機規格搭配 `acceptance` 參數時，遠端驗收議題直接建立的行為。

## Decisions

- 用「答案會不會改變承諾」判斷要不要問。否決「擋不擋動工」：試跑時模型一律判成不擋。
- 寫檔前就問。否決「先提交，再退回 `/grill-with-docs`」：那要為核可開例外，已提交的規格也還有洞。
- 最多直接問 3 題。否決不設上限：題目太多代表訪談還沒談完。
- 改在 PR #160 上再合併。否決先合併後補：`main` 會有一版已知會放行該問問題的 `/to-spec`。
- 不寫 ADR：這些都是容易改回來的技能措辭，沒過 ADR 門檻。

## Open questions

無。
