# Common Subcommand Tags

A starting point for suggesting the tags in a subcommand row (`/ops-script`), not a list to pick from. Tags are display text the author names freely, in the project's message language: `export   [停機 提權] 匯出資料`. They drive nothing — confirmation and elevation are calls the subcommand makes itself ([SKILL.md](SKILL.md)).

**Order of preference:** a word the project's other ops scripts already show beats any word here; one project saying both 停機 and 停服務 makes the operator learn two words for one thing. Use the words below when the project has none yet, or rename them to fit its domain.

**Bar for any tag:** seeing it would change the operator's choice or how they run it. A word with no criterion distinguishes nothing.

## Common words

| Word | English | Criterion | Usually pairs with |
| --- | --- | --- | --- |
| 停機 | downtime | A service is interrupted and does not come back by itself when the subcommand ends. | `confirm_change` |
| 重啟 | restart | A service is interrupted briefly and is back before the subcommand ends. | `confirm_change` |
| 覆寫 | overwrite | Existing data is replaced with content from elsewhere (restore, import, sync-over). | `confirm_change` |
| 刪資料 | delete | Deletes data the script cannot rebuild. | `confirm_change` |
| 斷線 | disconnect | May cut the path the operator connected in by (firewall, SSH, network, reboot). | `confirm_change` |
| 計費 | billing | Incurs real cost. | `confirm_change` |
| 對外 | external | People or systems outside can see the result (mail, notification, publish, DNS). | `confirm_change` |
| 提權 | elevated | Some of its commands need root or Windows administrator rights. | bash: `require_elevation` first, root lines through `as_root`; PowerShell: `Assert-OpsAdmin` first |
| 連網 | network | Needs outbound network access; an offline machine cannot run it. | — |
| 跨機 | remote | Connects to or changes another host. | — |

The last column is what the subcommand usually calls when the word is true; the tag itself calls nothing.

## Words that usually do not help

| Word | Why not |
| --- | --- |
| 危險, 破壞性 | No criterion, so each author tags differently; say what happens (停機 / 覆寫 / 刪資料). |
| 唯讀, 安全, 離線 | Inverse words: a subcommand with no tag already means it. |
| 需確認 | Says that it asks, not why; the reason is the tag. |
| 不可逆 | Too broad; say which consequence. |
| 需重開機 | It is 停機 plus 斷線. |
| 互動, 需在場 | Every subcommand must be able to run unattended. |
| 實驗性 | Maturity, not something the operator acts on. |
| root, 管理員 | Single-platform words; 提權 covers both. |
| 耗時, 高負載, 慢 | Drift with data volume and go stale first; put it in `--help` when it matters. |
| 改系統 | Nearly every installer has it, so it distinguishes nothing. |
| 機密 | A script defect to fix (do not print secrets), not a property to tag. |
