---
name: ops-script
description: 寫或改留在 repo 裡、反覆執行的運維腳本（bash 或 PowerShell）時的規則與骨架。當要新增部署、備份、還原、檢查類腳本（含留在 repo 可重跑的安裝器、連結器，如 manage.sh），要讓腳本同時有互動選單與子命令，要讓排程或 CI 呼叫腳本，或要修改既有運維腳本時使用。只跑一次就丟的引導流程不用它，那是 /wizard。
---

# Ops Script

An **ops script** stays in the repo and gets run again and again by an operator to change or check system state. One script, two ways in: no arguments on a terminal opens a menu; a subcommand runs directly, so a scheduler, CI or another script can call it.

Not this skill: a script run once and thrown away, walking a human through a manual procedure — that is `/wizard`.

Start from [skeleton.sh](skeleton.sh): copy it, rename it, replace the `hello` demo. The block between `# ---- BEGIN ops-lib v16 ----` and `# ---- END ops-lib ----` is **one verbatim unit**, never hand-edited. Where it lives follows whether the script must run alone:

- **Must run alone** (single-file download, `scp`, a USB stick): the block sits inline in the script.
- **Already needs repo files** (compose files, `.env`, migrations, the repo it links): the block may live as `scripts/lib/ops-lib.sh`, holding the block and nothing else, and each script sources it. Project-specific helpers go in a separate file. Check the file exists before sourcing and say what is missing.

To change the block, change the skeleton, bump the version, and sync every copy; two copies in one project carrying two different version numbers means one was missed (`grep -rn "BEGIN ops-lib"` shows them all). Edit the skeleton only; a fix made inside one copy is lost at the next sync.

**PowerShell script?** Read [POWERSHELL.md](POWERSHELL.md) too: same structure from [skeleton.ps1](skeleton.ps1), plus the encoding (UTF-8 with BOM), 5.1-and-7, confirmation and `-WhatIf` rules that exist only there. The rules below are written in bash terms; the function map in that file translates them.

## Rules

Hold every rule below; the skeleton already embodies the ones marked (S).

**Strict mode is a safety net.** Keep `set -euo pipefail` (S), and catch every failure that matters yourself — check, then `die` with a message. Traps the skeleton steers around:

- `read` at end of input returns non-zero: write `read -r x || …` and decide what EOF means (S, `confirm` treats it as No).
- `grep -q` closes the pipe early; under `pipefail` the upstream command dies of SIGPIPE and the pipeline reports failure. Use `grep -c` or capture first.
- `-u` with an empty array: expand it as `${arr[@]+"${arr[@]}"}` (S, `print_summary`); a plain `"${arr[@]}"` aborts on older bash.
- `local x=$(cmd)` swallows `cmd`'s failure, because `local` returns 0. Declare, then assign on the next line.
- `set -e` is ignored inside `if`/`||` conditions, so a function on the left of `||` never aborts midway; `((n++))` returns 1 when `n` is 0 — count with `n=$((n + 1))` (S).
- A membership test built by joining with spaces, `case " $list " in *" $x "*)`, passes `x="a b"` as one valid item; a later check that compares the whole string then sees a different value and skips its guard. Match a value from a fixed list with `pick_by_name` (S), which compares each name whole.

**Messages and diagnostics.**

- Diagnostics go to stderr; stdout carries only the output a caller would pipe (S).
- An error says what failed first, then how to fix it: `✗ title`, then indented fix lines (S, `die`).
- Colour carries three meanings and nothing else (S). An outcome: red, yellow, green, and only the `[FAIL]`/`[WARN]`/`[PASS]` label is coloured — the text after it stays in the default colour, which reads best on every theme. Waiting for the operator: every prompt and the step-mode pause starts its question line with a cyan `?`, printed even when colour is off, so the meaning never rests on colour alone. In a pick list that is the title line, where the reason is; the `輸入編號：` line under the items carries none, since the cursor already waits there. A heading: bold. Everything else stays uncoloured — `[SKIP]`, the total line, command echoes, the continue command, step notes; a colour that means two things means nothing. Use the normal colours, never the bright ones: bright yellow and green fade on light themes, and blue vanishes on dark ones.
- Colour turns off when stderr is not a terminal, `NO_COLOR` is non-empty, or `TERM=dumb` (S). It looks at stderr because the coloured screen goes there; `2> run.log` then gets no escape codes.
- Message language follows the target project's own language.

**Exit codes.** `0` done, `1` failed or the operator cancelled, `2` usage error (S). A cancel that returns `0` tells the calling script the action happened. Check-style subcommands report the check result through the exit code.

**No terminal.** Look at stdin only (S, `require_tty`). Pass `require_tty` the fix that names the missing option (`require_tty "改用 --pick 指定名稱，或在終端機中執行"`); its generic sentence is a fallback, and an operator told only "pass a value" cannot act on it.

- `--help` is never blocked by any check.
- No subcommand and no terminal: print usage, exit `2` (S). A default is never run silently.
- A subcommand missing a value: ask when stdin is a terminal (see **Asking the operator**), otherwise exit `2` — never pick for the operator ("restore the latest" included).
- A subcommand that changes something the operator must agree to first — stops a service, deletes or overwrites data, costs money, reaches outside — needs `-y` when unattended; interactively it goes through `confirm_change` (S, `[y/N]`, default No). Any other yes/no question uses `confirm`.

**Arguments and help.**

- An unknown argument exits `2` (S).
- `--help` prints only the `#/` lines at the top of the file (S). It is for the operator; notes for whoever edits the script go in plain `#` comments. It ends with the exit codes (S).
- Help syntax: `[ ]` marks optional, `...` (ASCII, never `…`) marks repeatable, as in `--pick 名稱[,名稱...]`; placeholders stay in the message language.
- Message words: an option is an argument starting with `-`; an argument is anything on the command line, so a catch-all that also sees positional values says 參數. An unrecognised one is 未知, never 不認得. Operator messages do not say 旗標.
- One table drives the menu, the `--help` list and the dispatch (S): the table is the `#/` subcommand rows, and a row `x-y` dispatches to `cmd_x_y`. Adding a subcommand is one row plus one function.
- A menu row answers two questions only: what the subcommand does, as verb + object, and its tags. Flags, caveats and exit-code meaning go to `--help` (S). In bash that is a per-subcommand group in the `#/` header: a `#/ <name>：caveat` line, then one `#/   -flag  meaning` line per flag — every indented line inside a group starts with `-`, because a `#/` line of three spaces and a lowercase word is a table row. In PowerShell it is `.PARAMETER`; a common parameter such as `-WhatIf` has no `.PARAMETER` of its own, so note it under `.PARAMETER Command` as `<name>：…`. Number, name and description fit in 80 columns, a CJK character counting as two. The operator scans the rows to pick one; every extra clause is read on every run.
- **Subcommand tags** sit between the name and the description, in brackets, separated by spaces: `export   [停機 提權] 匯出資料`. They are display text only — what the operator should know before picking the row — and drive no behaviour. The author names them freely, in the project's message language, in the order written, at most two per row — split the subcommand when it needs more. When it cannot be split (a restore is 停機, 覆寫 and 提權 at once), keep the two whose wrong pick costs most; `提權` yields first, because `require_elevation` (PowerShell `Assert-OpsAdmin`) stops the run on its first line and says why. The code does not count them. A tag is declared once: in bash after the name in the `#/` row, in PowerShell as `Tags` on the `$SubCommands` row (`Tags = @()` when none), and the menu and `--help` show the same text. When any row has tags, the menu pads the others to the widest tag column so descriptions line up, and a table with none gets no tag column (S, `tag_cell`). Pad the `#/` rows by hand too, so `--help` lines up.
- **Suggesting the tags.** When adding or changing a subcommand, first reuse the words the project's other ops scripts already show (grep their tag cells), then draw on [TAGS.md](TAGS.md) for common words and their criteria. Propose the set with the line of code behind each word and hand it to the human to settle; nothing is enforced. The script's test pins each subcommand's tag set, the empty set included.
- **Confirmation is the subcommand's own call (S).** A subcommand that needs the operator's agreement lists what will be affected, then calls `confirm_change "<prompt>"` before it changes anything; the prompt gives the reason, then what happens (see **Asking the operator**). `-y` passes; without `-y` and without a terminal it exits `2`; `--dry-run` skips the question. Nothing else enforces it — the script's test pins which subcommands exit `2` without `-y`. `skeleton.sh` `clean` is the worked example.
- **Elevation is per command, requested on the first line (S).** The script runs as the operator; each command that needs root goes through `as_root "$dry" <command>...` (same shape as `run`), so files it writes into the repo or `$HOME` stay the operator's. A root command left outside `as_root` fails loudly with `Permission denied`. A subcommand with any `as_root` line calls `require_elevation` as its first line, before parsing its arguments, so `--dry-run` is not exempt: `sudo -v` on a terminal, so the password prompt comes before any change; `sudo -n true` without one, exiting `2` with the NOPASSWD fix when it fails. Running the whole script under `sudo` (root with `SUDO_USER` set) exits `2` for every subcommand and prints the line without `sudo`; real root (root's cron, containers, CI) runs as before and `as_root` adds nothing. Probe identity through `_is_root`, which tests override. PowerShell keeps whole-process administrator on purpose; [POWERSHELL.md](POWERSHELL.md) says why.
- **Migration.** When syncing an existing script to ops-lib v9 or later, rewrite its old `[需確認]` rows into subcommand tags in the same change. From v10 the menu ends with the `0)` help row, so a test that scrapes subcommand rows off the screen matches `^ +[1-9][0-9]*\) `. Syncing a bash script to v11 also copies the dispatcher functions that sit outside the block (`_is_root`, `require_elevation`, `run_command`, `run`, `as_root`); in the same change wrap every root command in `as_root`, and move any schedule that ran `sudo <script> ...` to the operator's crontab with NOPASSWD for those commands. Syncing to v12 also copies `menu_items` and `menu_row` (PowerShell: the `help` line in `Invoke-OpsMenu`), because `select_one --help-with` now draws the caller's last item as the `0)` row. Syncing to v13 changes the `multiselect` prompt line, which now ends in `q 取消`; a test that matches that line changes with it. Syncing to v14 renames `confirm_tags` to `confirm_change`, which no longer prefixes 這會<tags>。, so each call's prompt says what happens; `run` no longer refuses unconfirmed commands. Also copy the dispatcher outside the block: the vocabulary table (`TAG_VOCAB`, `TAG_CONSEQ_N`) and the tag checks go, `tag_list` keeps the declared order, `refuse_sudo_run` takes over the sudo refusal, and every subcommand that had `提權` now calls `require_elevation` as its first line (PowerShell: `Confirm-OpsTags` → `Confirm-OpsChange`, `$TagVocab` goes, `Assert-OpsAdmin` moves into the subcommand's first line). Existing tag text stays valid. Syncing to v15 adds `ask_value` (PowerShell `Read-OpsValue`) and changes nothing existing; replace each hand-written `read` of a free value with it in the same change. Syncing to v16 colours the outcome labels, uncolours the text after `[FAIL]`, and starts every prompt with `? `; a test that matches a whole prompt line or a whole `[FAIL]` line changes with it, and a prompt the script wrote with its own leading `?` drops it.
- Square brackets belong to fixed vocabulary only — the tag brackets and `multiselect`'s `[x]`. A description carries no brackets of any kind: a qualifier (read-only) goes into the verb phrase ("唯讀檢查連結狀態"), or to `--help`; what the operator should know first is a tag.
- The subcommand menu is one `select_one --help-with usage` over the table rows (S, `run_menu`), titled 要做什麼？. Its last row, `0) help 顯示說明`, is laid out like a subcommand row (name column, empty tag cell, description) by `menu_items`, which passes it as the last item; choosing it prints the `--help` text to stderr and redraws the menu, so the operator reads flags and caveats without leaving; `select_one` handles 0 inside its loop and returns only 1..n. Other single picks leave `--help-with` off, and 0 stays out of range there. A menu choice prints the equivalent command line before running it (S).
- Every subcommand that changes the system supports `--dry-run`: print the commands that would run, change nothing (S, `run`).

**Results and picking (S).** `step` titles a phase; `pass`/`fail`/`warn`/`skip` record each outcome and `finish` prints the summary and exits `1` when any `fail` was recorded. A step that can fail is wrapped in `if cmd; then pass …; else fail …; fi` so it is counted, not aborted. `multiselect` takes a title and items and draws each row as `N) [x] name` (number first, padded to the width of the item count, so it lines up with the menu's `N) name`): the operator types `1 3 5-7` to toggle, `a` all, `n` none, `q` to cancel, Enter to confirm (case-insensitive, out-of-range numbers ignored). Confirmed picks come back on stdout, one number per line; nothing picked, `q`, or end of input returns `1` and the caller decides. `multiselect --checked "<numbers>"` opens with those rows checked (PowerShell `-Checked`); the numbers take the same form `multiselect` prints, so a previous result passes straight back. Checked rows are only the starting screen: Enter confirms what is checked now, and unattended the name flag still decides. A number outside the list exits `1` naming it — a bug in the caller. Which rows to check is the script's call. `select_one` is the single pick: same title and items, rows drawn as `N) name`, the title line ending in （q 取消）. A valid number picks at once and comes back on stdout; Enter, `q` or end of input returns `1`; anything else is reported and asked again. Every choice from a fixed list goes through these functions, and every free value through `ask_value` — a hand-written prompt outside ops-lib is a second reader that ops-lib fixes never reach. On a terminal: `multiselect` for any number of items, `select_one` for exactly one (never `multiselect` with a count check). Unattended: a flag of item **names** (`--pick alpha,gamma`) passed to `pick_by_name`, or a one-name flag (`--target beta`) passed to `pick_one_by_name`, which exits `2` when given more than one. Both return the same numbers on stdout as their terminal twin, so both paths share the code after them, and exit `2` naming the valid items when any name is unknown. A flag takes names because numbers follow the list's order: add an item and a scheduled `--pick 2` silently points at another one. Item names are what the operator types, so keep them free of commas.

**Asking the operator (S).** A **prompt** is any point where the script waits for the operator's answer: a confirmation, a pick, or a free value. Step-mode pauses are not prompts. In a normal run the step description is not printed, so the prompt is the only text the operator reads before answering; it carries its own reason.

- **Reason first, then the ask.** Say why the answer is needed now (what it feeds, what cannot be undone), then what is asked:

  | Kind | Unclear | Clear |
  | --- | --- | --- |
  | Confirm | `確定？[y/N]` | `匯入前要先停止 web 服務，期間網站無法連線。停止 web 服務？[y/N]` |
  | Confirm | `刪除以上目錄？[y/N]` | `以上 3 個目錄是上次匯出的暫存，刪了無法復原。刪除？[y/N]` |
  | Value | `路徑：` | `匯出的備份要寫到哪個目錄？之後還原要指定同一個目錄：` |
  | Value | `請輸入設定檔：` | `要套用哪一份設定檔？會覆寫目前的 /etc/app.conf：` |

- **Ask where the answer is used.** Put the prompt inside the step that consumes it, right after its `step` call, so the step title stands above it. Values asked up front, before the first step, lose the link to the step that needs them.
- **Free values go through `ask_value` (S).** `ask_value --flag --dir --value "$dir" [--default ./out] [--check fn] "<prompt>"` serves both paths: a flag value is only checked (exit `2` with the check's reason when it fails, no prompt, no registering); no flag value and no terminal exits `2` naming the flag, and the default is never used unattended; on a terminal it shows `[default]`, Enter takes the default or asks again when there is none, a failed check prints its reason and asks again, end of input prints the continue command and exits `1`, and `q` is an ordinary value. The answer lands in `ASK_VALUE`, and the function registers `--flag <value>` itself — never call it inside `$(...)`, where that registering is lost in the subshell. `fn` gets the value, prints the reason on stdout and returns non-zero when it fails. The value is printed in the continue command, so a secret never goes through `ask_value`. An environment variable the operator set explicitly may stand in for the flag (`--value "${dir:-${HELLO_DIR:-}}"`); `skeleton.sh` `hello` is the worked example.

**Steps and resuming (S).** A subcommand that wants step mode accepts `--step` and calls `enable_step_mode`; `step "title" "line"...` then pauses before each step. A script that stops before it finishes prints a **continue command** to stderr: on `q` or end of input at a step-mode pause, and at `finish` whenever a `fail` was recorded. It is `→ <script> <subcommand> <original arguments> <registered arguments>`, never with `-y` added: a confirmation the operator answered interactively is asked again on the rerun. Resuming works because of three rules:

- Every step must be rerunnable: a rerun converges on the same end state and never errors because the work already exists (`mkdir -p`, not `mkdir`).
- A step that is slow or cannot be redone checks the system state first and calls `skip` when the work is already done.
- The step description is optional, 1–3 lines, and answers three questions: what it changes, what a rerun does, and what state the system is in if the operator stops here.

When a subcommand asks the operator for a value, call `resume_arg <argument>...` with the equivalent argument (`resume_arg --pick alpha,gamma` after the `multiselect`), so the continue command does not ask again. `run_command` records the original arguments; `resume_arg` only adds. Values that came from the command line are already recorded and are not registered again.

**Bash version.** The skeleton runs on any bash 4 or newer and uses no nameref. A nameref (`local -n`) needs bash 4.3; if you add one, say so in the script's header.

**Shape.**

- No cap on file length; functions stay short and do one thing; indentation stays within 3 levels.
- Wrap the main flow in `main` and guard its call with the test seam (S): `<script-name>_LIB=1` (rename the skeleton's `SKELETON_LIB` in all three places), compared strictly against `"1"`. Tests source the script under that variable and call functions directly.
- Sourcing without the seam is refused (S), because `exit` and `set -e` would leak into the operator's shell.
- Tests live outside the script folder, in `tests/<source-folder>/test-<script>.sh` (`scripts/backup.sh` → `tests/scripts/test-backup.sh`). Mirror the folder name one level only, flat inside; keep the script folder's top level to entry points so a person scanning it finds the right one. A project that already has its own test convention follows it instead. Run each test and check on its own system: bash tests and checks on Linux (WSL on Windows), PowerShell tests on Windows (write PowerShell tests as `.ps1`, not as a bash script that drives `pwsh`); when the local machine cannot, leave it to CI. A CI job on Windows runs no bash, and a CI job on Linux runs no PowerShell.
- Comments follow the target project's comment language.

**Editing an existing script.** When it breaks these rules, ask the user whether to overhaul the whole script before touching it. Fix only what was asked until they answer.

## Verifying what you wrote

Done when each step below has run, or was skipped with a stated reason:

1. `bash -n <script>` passes.
2. `shellcheck <script>` shows zero findings on default rules. When it is not installed but `uv` is, run `uvx --from shellcheck-py shellcheck <script>` (a temporary download, not an install). With neither, skip it and say so; installing it is the user's call.
3. Exercise it through `--dry-run` and the `<script-name>_LIB=1` seam. Running a changing subcommand for real is the user's call, not part of verification.
4. `--help </dev/null` exits `0`; no arguments with `</dev/null` exits `2`; an unknown option and an unknown subcommand exit `2`.
