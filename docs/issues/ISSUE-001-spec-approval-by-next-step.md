# 本機規格寫好就提交，執行下一步才算核可

Blocked by: none

## Why

`/to-spec` 寫好規格後會停下來問能否發佈，並預告提交細節與下一步；發佈後又把下一步報一次。使用者多回一輪，真正要判斷的事反而被流程說明蓋住。`/grill-with-docs` 已經是「寫好、提交、報一個下一步，執行即確認」，規格應該比照。

## Scope

- `/to-spec` 的發佈與收尾。
- `/to-architecture` 的收尾。
- `/run-queue`、`/implement-spec` 對「核可」的說法。
- `GLOSSARY.md` 的「發佈」。

## Promises

落地時移入 `docs/capabilities/issue-tracker.md`。

- PR-TRACKER-22 — `/to-spec` 把規格放本機議題時，寫入檔案並 commit，不先請使用者確認；使用者回覆要改時，改完再 commit 一次。
- PR-TRACKER-23 — `/to-spec` 把規格放遠端議題時，先顯示草稿，使用者同意後才建立議題；請求確認時只列需要使用者判斷的事，不預告提交細節與下一步。
- PR-TRACKER-24 — `/to-spec` 發佈後的回報只有四項：規格位置、需要使用者判斷的事（沒有就省略）、一個附觸發原因的下一步，以及一句「執行下一步就代表確認，要改直接回覆」。PR-TRACKER-18 要求的成功指標提醒與參數不可用的回報不受此限。
- PR-TRACKER-25 — `/to-spec` 的下一步只報第一個符合的：有不先回答就無法動工的未決問題 → `/grill-with-docs`；多 session 且技術棧、資料模型或 API 契約還不在真相層 → `/to-architecture`；有 UI → `/frontend-spec`；多 session → `/to-tickets`；其餘 → `/implement`。不影響動工的未決問題只列出來，不改變下一步。
- PR-TRACKER-26 — `/to-architecture` 的下一步只報第一個符合的：有 UI → `/frontend-spec`；多 session → `/to-tickets`；其餘 → `/implement`。
- PR-TRACKER-27 — 本機規格的 commit 不算核可；使用者對它執行下一個技能才算。`/implement-spec` 把使用者對該規格的叫用視為核可證據。
- PR-TRACKER-28 — `/to-tickets` 仍先顯示整組票，使用者同意後才 commit；`/run-queue` 把人工關卡寫成票的核可，不再宣稱規格是核可後才 commit。

## Terms

**發佈**：
規格或票正式放進議題追蹤器的那一步。**遠端議題**是建立議題；本機追蹤器上是寫入檔案**並 commit** — 未 commit 的規格或票仍是草稿，`/run-queue` 不會開工。票與遠端的規格先經使用者核可才發佈；本機的規格發佈時還沒核可，使用者執行下一個技能才算。
_Avoid_: 寫入（寫了沒 commit 不算發佈）、推送（發佈不 push，push 歸 `/git-pr`）、核可（本機規格的發佈不代表核可）

## Out of scope

- `/to-tickets` 的確認流程：票的發佈 commit 是 `/run-queue` 認定的核可，拿掉確認會讓沒看過的票被自動執行。
- `/diagnosing-bugs` 的整串路線：那是修完 bug 後的選擇性建議。
- `/to-architecture` 寫檔前先顯示草稿的規則：這次只改它的收尾。

## Decisions

- 本機規格先 commit 再給使用者看。否決「先問能否發佈」：本機 commit 可退，多問一輪不划算。
- 遠端規格維持先問。否決「一律直接發佈」：發出去的議題收不回。
- 下一步只報一個。否決「列出整串路線」：後面的下一步由下一個技能自己報。
- 不寫 ADR：這些都是容易改回來的技能措辭，沒過 ADR 門檻。

## Open questions

無。
