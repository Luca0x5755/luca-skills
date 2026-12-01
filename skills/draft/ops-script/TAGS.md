# Subcommand Tags

The closed vocabulary for the tags in a subcommand row (`/ops-script`). The row shows the tags between the name and the description, in this order, in the project's message language: `export   [停機 提權] 匯出資料`. The skeleton declares the same ten words as its vocabulary table; a word outside it is a script error (exit `1`, naming the word and the subcommand).

**Admission bar:** a word is in only if seeing it would change the operator's choice or how they run it.

## Consequence tags

What the subcommand does to the system or the world. Any one of them makes the subcommand go through `confirm_tags` / `Confirm-OpsTags` before it changes anything, and `-y` / `-Yes` when unattended. Listed in menu order.

| Word | English | Criterion |
| --- | --- | --- |
| 停機 | downtime | A service is interrupted and does not come back by itself when the subcommand ends. |
| 重啟 | restart | A service is interrupted briefly and is back before the subcommand ends. |
| 覆寫 | overwrite | Existing data is replaced with content from elsewhere (restore, import, sync-over). |
| 刪資料 | delete | Deletes data the script cannot rebuild. |
| 斷線 | disconnect | May cut the path the operator connected in by (firewall, SSH, network, reboot). |
| 計費 | billing | Incurs real cost. |
| 對外 | external | People or systems outside can see the result (mail, notification, publish, DNS). |

## Prerequisite tags

What must hold before the subcommand runs. They never trigger confirmation. Listed after the consequence tags.

| Word | English | Criterion |
| --- | --- | --- |
| 提權 | elevated | Some of its commands need root or Windows administrator rights. bash: the dispatcher gets sudo credentials before entering the subcommand and only the `as_root` lines run as root. PowerShell: the whole process must be administrator, checked before entering; exit `2` and print the rerun line. Neither relaunches itself. |
| 連網 | network | Needs outbound network access; an offline machine cannot run it. |
| 跨機 | remote | Connects to or changes another host. |

## Rejected words

| Word | Why not |
| --- | --- |
| 危險, 破壞性 | No criterion, so each author tags differently; split into 停機 / 覆寫 / 刪資料. |
| 唯讀, 安全, 離線 | Inverse words: a subcommand with no tag already means it. |
| 需確認 | Says that it asks, not why; confirmation is derived from the consequence tags. |
| 不可逆 | Too broad; the consequence tags already cover each case. |
| 需重開機 | It is 停機 plus 斷線. |
| 互動, 需在場 | Every subcommand must be able to run unattended. |
| 實驗性 | Maturity, not a consequence. |
| root, 管理員 | Single-platform words; unified as 提權. |
| 慢 | Synonym of 耗時. |
| 耗時, 高負載 | Drift with data volume and go stale first; put it in `--help` when it matters. |
| 改系統 | Nearly every installer has it, so it distinguishes nothing. |
| 機密 | A script defect to fix (do not print secrets), not a property to tag. |
