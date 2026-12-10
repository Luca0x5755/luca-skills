---
name: ops-script
description: 寫或改留在 repo 裡、反覆執行的運維腳本（bash 或 PowerShell）時的規則與骨架。當要新增部署、備份、還原、檢查類腳本（含留在 repo 可重跑的安裝器、連結器，如 manage.sh），要讓腳本同時有互動選單與子命令，要讓排程或 CI 呼叫腳本，或要修改既有運維腳本時使用。只跑一次就丟的引導流程不用它，那是 /wizard。
---

# Ops Script

An **ops script** stays in the repo and is rerun by an operator to change or check system state: no arguments on a terminal opens a menu; a subcommand runs directly, for a scheduler, CI or another script. A once-only walkthrough is `/wizard`.

Start from [skeleton.sh](skeleton.sh): copy it, rename it, replace the `hello` and `clean` demos. **PowerShell?** Start from [skeleton.ps1](skeleton.ps1) and read [POWERSHELL.md](POWERSHELL.md) too; the rules below hold for both, written with the bash names, and its function map translates them.

## ops-lib

The block between `# ---- BEGIN ops-lib v16 ----` and `# ---- END ops-lib ----` is **one verbatim unit**: edit the skeleton, bump the version, sync every copy. A fix made inside one copy is lost at the next sync; two copies in one project with two different version numbers means one was missed (`grep -rn "BEGIN ops-lib"`).

- **Must run alone** (single-file download, `scp`, a USB stick): the block sits inline.
- **Already needs repo files** (compose files, `.env`, the repo it links): the block may live alone in `scripts/lib/ops-lib.sh`, sourced by each script; check the file exists first and say what is missing. Project helpers go in another file.

**Syncing a copy** replaces the block and the dispatcher together, because the dispatcher calls into the block: in bash every function from `usage` through `as_root`, in PowerShell from `Get-OpsRowTags` through `Invoke-OpsMenu`. Then run the script's tests; `git log -p` on the skeleton shows what changed.

## Rules

The skeleton already does what is marked (S); keep it.

**Strict mode is a safety net.** Keep `set -euo pipefail` (S) and catch every failure that matters yourself: check, then `die` with a message. Traps:

- `read` at end of input returns non-zero: write `read -r x || …` and decide what EOF means.
- `grep -q` exits early; under `pipefail` the upstream dies of SIGPIPE. Use `grep -c` or capture first.
- `-u` with an empty array: expand as `${arr[@]+"${arr[@]}"}`; a plain `"${arr[@]}"` aborts on older bash.
- `local x=$(cmd)` swallows `cmd`'s failure. Declare, then assign on the next line.
- `set -e` is ignored inside `if`/`||` conditions; `((n++))` returns 1 when `n` is 0 — count with `n=$((n + 1))`.
- `case " $list " in *" $x "*)` passes `x="a b"` as one item. Match against a fixed list with `pick_by_name`, which compares whole names.

**Output.** Diagnostics go to stderr; stdout carries only what a caller would pipe (S). An error says what failed, then indented fix lines (S, `die`). Messages and comments follow the project's language.

**Colour carries three meanings and nothing else** (S): an outcome (only the `[PASS]`/`[WARN]`/`[FAIL]` label, green/yellow/red), waiting for the operator (a cyan `?` starting every prompt, printed even without colour), a heading (bold). Everything else stays uncoloured. Use the normal colours, never the bright ones: bright yellow and green fade on light themes. Colour turns off when stderr is not a terminal, `NO_COLOR` is non-empty, or `TERM=dumb` (S).

**Exit codes** (S): `0` done, `1` failed or cancelled, `2` usage error. A check subcommand reports its result through the exit code.

**Unattended.** "No terminal" means stdin only (S, `require_tty`); pass `require_tty` the fix that names the missing option (`require_tty "改用 --pick 指定名稱，或在終端機中執行"`).

- `--help` is never blocked. No subcommand and no terminal: usage, exit `2` (S); nothing runs by default.
- A missing value: ask on a terminal (see **Asking the operator**), otherwise exit `2` — never pick for the operator, "the latest" included.
- Every subcommand that changes the system supports `--dry-run`: print the commands, change nothing (S, `run`).

**Help and the table.** One table drives the menu, `--help` and dispatch (S): the `#/` subcommand rows; a row `x-y` dispatches to `cmd_x_y`. A new subcommand is one row plus one function.

- `--help` prints the `#/` header only (S); notes for editors go in plain `#` comments.
- A menu row says what the subcommand does (verb + object) and its tags, nothing more; number, name, tags and description fit 80 columns, CJK counting two. Flags and caveats go in a `#/ <name>：caveat` group in the header, one `#/   -flag  meaning` line per flag — every indented line there starts with `-`, since three spaces and a lowercase word is a table row.
- Help syntax: `[ ]` optional, ASCII `...` repeatable (`--pick 名稱[,名稱...]`). Operator words: 參數 for any argument, 未知 for an unrecognised one, never 旗標 or 不認得. An unknown argument exits `2` (S).
- Descriptions carry no brackets: a qualifier goes into the verb phrase ("唯讀檢查連結狀態"); what the operator must know first is a tag.
- The menu is `select_one --help-with usage` (S, `run_menu`); other single picks leave `--help-with` off.

**Subcommand tags** sit between name and description, in brackets: `export   [停機 提權] 匯出資料`. Display text only, driving nothing; the author names them in the project's language, in the order written, at most two per row — split a subcommand that needs more. When it cannot be split, keep the two whose wrong pick costs most; `提權` yields first, because `require_elevation` stops the run on its first line and says why. Declare them once in the `#/` row (S), padded by hand so `--help` lines up.

To suggest tags, first reuse the words the project's other ops scripts show (grep their tag cells), then [TAGS.md](TAGS.md). Propose each word with the line of code behind it; the human settles. The script's test pins each subcommand's tag set, the empty set included.

**Confirmation** is the subcommand's own call (S). A subcommand that stops a service, deletes or overwrites data, costs money or reaches outside lists what will be affected, then calls `confirm_change "<prompt>"` before changing anything: `-y` passes, no `-y` and no terminal exits `2`, `--dry-run` skips it, default No. Other yes/no questions use `confirm`. The script's test pins which subcommands exit `2` without `-y`. `clean` is the worked example.

**Elevation is per command** (S). The script runs as the operator; each root command goes through `as_root "$dry" <command>...` (shaped like `run`), so files written into the repo or `$HOME` stay the operator's. A subcommand with any `as_root` line calls `require_elevation` as its first line, before parsing arguments, so `--dry-run` is not exempt and a missing password fails before any change. The whole script under `sudo` (root with `SUDO_USER` set) exits `2` for every subcommand (`refuse_sudo_run`); real root (cron, containers, CI) runs normally. Probe identity through `_is_root`, which tests override.

**Picking** (S). Every choice from a fixed list goes through ops-lib and every free value through `ask_value`: a hand-written prompt never gets ops-lib's fixes.

- Terminal: `multiselect "<title>" <item>...` for any number, `select_one` for exactly one (never `multiselect` plus a count check). Picks come back on stdout as numbers, one per line; cancel returns `1` and the caller decides.
- `multiselect --checked "<numbers>"` opens with those rows checked, in the form it prints. Checked rows are only the starting screen: unattended, the name flag still decides.
- Unattended: a flag of item **names** through `pick_by_name` (`--pick alpha,gamma`) or one name through `pick_one_by_name` (`--target beta`). Both return the numbers their terminal twin would and exit `2` naming the valid items. Names, because a scheduled `--pick 2` silently points elsewhere once an item is added. Keep names free of commas.

**Results** (S). `step` titles a phase; `pass`/`fail`/`warn`/`skip` record outcomes; `finish` prints the summary and exits `1` on any `fail`. Wrap a step that can fail in `if cmd; then pass …; else fail …; fi` so it is counted, not aborted.

**Asking the operator.** A **prompt** (confirm, pick or free value) carries its own reason: a normal run prints no step descriptions.

- **Reason first, then the ask** — why the answer is needed now, then what is asked:

  | Kind | Unclear | Clear |
  | --- | --- | --- |
  | Confirm | `刪除以上目錄？[y/N]` | `以上 3 個目錄是上次匯出的暫存，刪了無法復原。刪除？[y/N]` |
  | Value | `路徑：` | `匯出的備份要寫到哪個目錄？之後還原要指定同一個目錄：` |

- **Put the prompt inside the step that consumes it**, right after its `step` call, so the step title stands above it.
- `ask_value --flag --dir --value "$dir" [--default ./out] [--check fn] "<prompt>"` (S) serves both paths: a flag value is only checked (exit `2` with the reason); no value and no terminal exits `2` naming the flag, and the default is never used unattended. The answer lands in `ASK_VALUE` and the function registers `--flag <value>` for the continue command itself — never call it inside `$(...)`, where that is lost. `fn` gets the value and, on failure, prints the reason and returns non-zero. The value is printed in the continue command, so a secret never goes through `ask_value`. An environment variable the operator set may stand in for the flag (`--value "${dir:-${HELLO_DIR:-}}"`); `hello` is the worked example.

**Steps and resuming** (S). A subcommand that wants step mode accepts `--step` and calls `enable_step_mode`; `step "title" "line"...` then pauses before each step. A run that stops early (`q` or end of input at a pause, or any `fail` at `finish`) prints a **continue command**: `→ <script> <subcommand> <original arguments> <registered arguments>`, never with `-y` added — a confirmation answered interactively is asked again. Resuming works because:

- Every step must be rerunnable: a rerun converges on the same end state (`mkdir -p`, not `mkdir`).
- A step that is slow or cannot be redone checks the system state first and calls `skip` when the work is already done.
- A step description is optional, 1–3 lines: what it changes, what a rerun does, and what state the system is in if the operator stops here.

After an interactive pick, call `resume_arg` with the equivalent argument (`resume_arg --pick alpha,gamma`) so the continue command does not ask again; values from the command line are already recorded.

**Shape.**

- Indentation stays within 3 levels. Runs on bash 4+ without nameref; a nameref needs bash 4.3 — say so in the header.
- `main` is guarded by the test seam (S): `<script-name>_LIB=1` (rename `SKELETON_LIB` in all three places), compared strictly against `"1"`. Sourcing without it is refused (S).
- Tests live in `tests/<source-folder>/test-<script>.sh` (`scripts/backup.sh` → `tests/scripts/test-backup.sh`), one level, flat; a project with its own convention keeps it. Bash tests run on Linux (WSL on Windows), PowerShell tests (`.ps1`) on Windows; when the local machine cannot, leave it to CI.

**Editing an existing script** that breaks these rules: ask whether to overhaul it first; fix only what was asked until the user answers.

## Verifying what you wrote

Done when each step has run, or was skipped with a stated reason:

1. `bash -n <script>` passes.
2. `shellcheck <script>` shows zero findings; without it but with `uv`, `uvx --from shellcheck-py shellcheck <script>`. Neither: skip and say so.
3. Exercise it through `--dry-run` and the `_LIB=1` seam. Running a changing subcommand for real is the user's call.
4. `--help </dev/null` exits `0`; no arguments `</dev/null` exits `2`; an unknown option and an unknown subcommand exit `2`.
