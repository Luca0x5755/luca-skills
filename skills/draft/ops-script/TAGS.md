# Subcommand Tags

The closed vocabulary for the tags in a subcommand row (`/ops-script`), and every rule for writing, deciding and enforcing them. `(S)` marks what the skeleton already does. PowerShell forms of the same rules are in [POWERSHELL.md](POWERSHELL.md).

**Admission bar:** a word is in only if seeing it would change the operator's choice or how they run it.

## Writing tags

- Tags sit between the name and the description, in brackets, separated by spaces: `export   [停機 提權] 匯出資料`. In the project's message language; translating them changes the vocabulary table and the rows together.
- A tag is declared once, as display text: in bash after the name in the `#/` row, in PowerShell as `Tags` on the `$SubCommands` row (`Tags = @()` when none). The menu and `--help` show the same text.
- At most three per row — split the subcommand when it needs more; the code does not count them.
- In vocabulary order: the consequence tags first, in the order of the table below, then the prerequisite tags. In bash a row out of order is a script error (S, exit `1`, naming the subcommand and the correct order), because `--help` prints the `#/` row as written; PowerShell sorts `Tags` itself.
- A word outside the vocabulary is a script error (S, exit `1`, naming the word and the subcommand).
- When any row has tags, the menu pads the others to the widest tag column so descriptions line up, and a table with none gets no tag column (S, `tag_cell`). Pad the `#/` rows by hand too, so `--help` lines up.
- Square brackets belong to fixed vocabulary only — the tag brackets and `multiselect`'s `[x]`. A description carries no brackets of any kind: a qualifier (read-only) goes into the verb phrase ("唯讀檢查連結狀態"), or to `--help`; the kind of risk is a tag.

## Deciding the tags

When adding or changing a subcommand, go through the ten words below one by one and write down, per word, the line of code that triggers it, or "none" — for `提權` in bash, the `as_root` lines. Hand the list to the human to settle. The script's test pins each subcommand's tag set, the empty set included.

## Consequence tags

What the subcommand does to the system or the world. Listed in menu order.

A subcommand with any of them must call `confirm_tags "<prompt>"` before it changes anything, after listing what will be affected; the prompt opens with 這會<tags>。 (S). `run` refuses to execute (exit `1`, naming the subcommand) when a tagged subcommand skipped it; `--dry-run` is exempt. `-y` passes; without `-y` and without a terminal it exits `2`. `skeleton.sh` `clean` is the worked example.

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
| 提權 | elevated | Some of its commands need root or Windows administrator rights. How the script gets them is platform mechanism: bash in [SKILL.md](SKILL.md), PowerShell in [POWERSHELL.md](POWERSHELL.md). |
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
| 耗時, 慢, 高負載 | Drift with data volume and go stale first; put it in `--help` when it matters. |
| 改系統 | Nearly every installer has it, so it distinguishes nothing. |
| 機密 | A script defect to fix (do not print secrets), not a property to tag. |
