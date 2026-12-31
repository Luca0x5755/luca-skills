# `/implement` 做完後依分支狀況報下一步

## Why

`/implement` 做完後，只要沒有剩下的票，就一律把下一步報成 `/branch-cleanup`。那個技能清的是多次修訂在分支上留下的殘渣；實際使用上，多數工作跑一次 `/implement` 就做完，接著直接開 PR，報出來的下一步是錯的。`/branch-cleanup` 自己的下一步也寫死 `/git-pr`，在 GitLab 專案會指錯。

## Scope

- `skills/core/implement/SKILL.md` §6 的下一步判準。
- `skills/core/branch-cleanup/SKILL.md` §4 的下一步。
- 描述這段流程的 `skills/core/ask-luca/SKILL.md`、`README.md`、`assets/flow.svg`。

## Promises

PR-TRACKER-36 — `/implement` 做完後的下一步只報第一個符合的：同一份規格還有未完成的票 → `/implement`（先 `/clear`）；規格拆成多張票且這是最後一張 → `/branch-cleanup`；其餘不管有沒有規格，依 PR-TRACKER-37 報開 PR 的技能。
PR-TRACKER-37 — `/implement` 與 `/branch-cleanup` 報開 PR 的下一步時依遠端平台選：GitHub → `/git-pr`；GitLab → `/git-mr`；沒有遠端 → 不報下一步，說明已提交在本機。
PR-TRACKER-38 — `/ask-luca`、`README.md` 與 `assets/flow.svg` 都寫明 `/branch-cleanup` 是規格拆成多張票的分支才需要，單張票做完直接開 PR。

## Out of scope

- `/run-queue` 與 `/implement-spec`：前者不報 `/implement` 的下一步，也略過 `/branch-cleanup`；後者自己收尾。
- 自動推送或開 PR：`/implement` 仍只報下一步，由使用者執行。
- `/branch-cleanup` 的清理行為與可用時機：使用者隨時可以自己叫用。
- `/git-mr` 從 `draft/` 畢業：依既有的畢業流程另外判斷。

## Decisions

- **以「規格是否拆成多張票」決定要不要報 `/branch-cleanup`。** 每張票在各自的 session 完成，沒有一個 session 看過整條分支，正是這個技能要補的洞。
  - 否決「有規格就報」：過去的使用紀錄裡，一次做完的工作有規格時並沒有更常跑清理，照這個判準多半仍會指錯。
  - 否決「永遠不報」：多張票的分支最需要清理時沒有人提醒。
  - 否決看 diff 大小：門檻只能憑感覺定，大 diff 也不等於有殘渣。
  - 否決看分支上有沒有更早的 commit：`/grill-with-docs` 會先提交詞彙表或 ADR，之後的小改動會被誤判成需要清理。
  - 代價：單張票做完後想清理，要自己叫 `/branch-cleanup`。
- **拆成幾張票從分支的 git 歷史查，不靠對話記憶。** 做完的票已從 `docs/issues/` 刪除，而且前幾張票的對話已經清掉。
- **平台先看 `git remote get-url origin`，看不出來才查 `docs/agents/issue-tracker.md`。** 自架 GitLab 的網址不一定看得出平台。
- **`/git-mr` 還在 `draft/` 就引用它。** 否決畢業前一律報 `/git-pr`：它靠 `gh`，在 GitLab 上不能用。代價：從 plugin 安裝的 GitLab 使用者會被指到還沒發佈的技能。

## Open questions

- 遠端既不是 GitHub 也不是 GitLab 時報什麼：沒有討論過，目前沒有對應的開 PR 技能；等真的有這種專案使用時決定。
