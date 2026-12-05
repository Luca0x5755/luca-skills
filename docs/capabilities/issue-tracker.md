# 議題追蹤器

本機與遠端兩套並存、依規模分流；判準與兩邊的操作寫在 [`docs/agents/issue-tracker.md`](../agents/issue-tracker.md)，技能一律指向該檔。判準的來源是 `skills/core/setup-skills/issue-routing.md`，逐字寫進該檔。
服務對象是維護這套技能的人，與使用這些技能的專案維護者。
本檔保留已發佈規格的 promise ID；修改行為時沿用原 ID。

## Promises

PR-TRACKER-01 — `docs/agents/issue-tracker.md` 頂部寫分流判準，判準只寫這一處；下接本機與遠端兩小節，各記建立、列出、阻塞關係、正文位置。
PR-TRACKER-02 — 工作本機或遠端，依 `docs/agents/issue-tracker.md` 頂部的分流判準分流。
PR-TRACKER-03 — 沒有 remote 時，遠端小節寫「不存在」，所有技能退化為只用本機。
PR-TRACKER-04 — `/setup-skills` Section A 同時記錄兩套，遠端小節包含該追蹤器的非關閉引用寫法。
PR-TRACKER-05 — retired：由 PR-TRACKER-16、17 取代
PR-TRACKER-06 — `/triage` 的外來議題、`/wayfinder` 的 map 與決策票固定走遠端，不提議、不詢問。
PR-TRACKER-07 — retired：由 PR-TRACKER-18 取代
PR-TRACKER-08 — retired：由 PR-TRACKER-19 取代
PR-TRACKER-09 — `implement`、`implement-spec` 依判準指到的位置讀取與完成議題；`implement-spec` 現有的跨追蹤器行為不退步。
PR-TRACKER-10 — retired：由 PR-TRACKER-20 取代
PR-TRACKER-11 — `audit-truth` 的漂移票固定只讀遠端；沒有 remote 時只看宿主漂移帳本。`diagram` 讀判準指到的位置。
PR-TRACKER-12 — retired：`feasibility` 技能已刪除，其成功指標移交 `/to-spec`（PR-TRACKER-18）。
PR-TRACKER-13 — 本 repo 的 `issue-tracker.md` 與 `CLAUDE.md` 的追蹤器小節改成雙套；`GLOSSARY.md` 遠端議題條的措辭與 PR-TRACKER-02 一致。
PR-TRACKER-14 — `bash scripts/check.sh` 通過。
PR-TRACKER-15 — retired：由 PR-TRACKER-18 取代
PR-TRACKER-16 — `to-spec` 預設把規格發佈為本機議題；帶 `remote` 參數才放遠端，沒帶參數時只在預期要多個 PR 時提議遠端並附一行理由、使用者確認一次，其餘不提議、不詢問。
PR-TRACKER-17 — 票一律為本機議題（`/wayfinder` 的決策票除外）。遠端規格帶 `## 交付段` 清單；`to-tickets` 依已合併 PR 的引用推出第一個未合併的交付段，經使用者確認一次後只把它切成本機票，每張票的 `## Context` 第一行寫明所屬的 `Spec: #<規格編號>（交付段 N）`。
PR-TRACKER-18 — `to-spec` 只在帶 `acceptance` 參數時於遠端建驗收議題，並複製成功指標；PR 以非關閉引用指向它，由人驗收後手動關。沒帶參數不詢問；規格有成功指標卻沒有驗收議題時，發佈回報附一行說明指標無處量測。
PR-TRACKER-19 — 本機議題做不完時，在遠端建帶交付段清單的規格：目前分支的工作為交付段 1，未完成票的內容併入後續交付段；同一次 commit 以 `git rm` 刪除本機規格與剩餘的票。不設遠端轉本機的反向流程。
PR-TRACKER-20 — `run-queue` 接受從遠端規格交付段切出的本機票；PR 對規格的引用，最後一段且全部票完成時用關閉引用，否則用非關閉引用加 `（交付段 N）`。
PR-TRACKER-21 — `/setup-skills` 每次執行都把 `issue-routing.md` 逐字寫成 `docs/agents/issue-tracker.md` 的 `## 分流判準`；重跑時與來源不同就秀差異、提議更新。

## 驗證

- `bash scripts/check.sh`：PR-TRACKER-14，整體不變量。
- 本機議題的檢查不在 `check.sh`：`issues-check` workflow（`.github/workflows/issues-check.yml` → `.github/scripts/check-issues.sh`）跑它。
- 其餘 promise 是語意判斷，沒有機械檢查；依據是各技能的 `SKILL.md`。
- PR-TRACKER-04 的非關閉引用寫法與其依據，見 `docs/agents/issue-tracker.md` §遠端。
