# Ops Script in PowerShell

The PowerShell half of `/ops-script`. The bash rules in [SKILL.md](SKILL.md) hold here too (one script two ways in, exit codes, `--dry-run` as `-WhatIf`, ops-lib copied verbatim); this file carries only what differs.

Start from [skeleton.ps1](skeleton.ps1). The block between `# ---- BEGIN ops-lib v16 ----` and `# ---- END ops-lib ----` is copied verbatim, same sync rule and same version number as the bash block. The test seam is `SKELETON_LIB=1` (rename it per script), compared strictly against `"1"`; dot-sourcing without it is refused.

## Rules

**Encoding: UTF-8 with BOM, always.** Windows PowerShell 5.1 reads a BOM-less file in the machine's ANSI code page, so a script holding any non-ASCII character fails to parse on a Traditional or Simplified Chinese machine while passing on a UTF-8 developer box. Most file-writing tools emit no BOM: after writing, check the first three bytes are `EF BB BF` (`head -c3 file | od -An -tx1`).

**Runs on both Windows PowerShell 5.1 (`powershell.exe`) and PowerShell 7 (`pwsh`).** Stay inside the 5.1 language: no ternary, no `??`, no `&&`/`||` between pipelines, no `$PSStyle`. Verify on both — the parser (`[System.Management.Automation.Language.Parser]::ParseFile`), `-WhatIf`, and the no-terminal exit code.

**Confirmation is hand-written, default No.** The built-in `-Confirm` prompt and `ShouldContinue` run on Enter; a destructive action must not. `Confirm-Ops` answers `$true` only for `y`/`yes`, and end of input is No. `SupportsShouldProcess` exists only to provide `-WhatIf`: `Invoke-OpsRun` prints the command, then asks `$PSCmdlet.ShouldProcess`. It also exposes `-Confirm`, which is that built-in prompt and not this project's confirmation path. `Invoke-OpsRun` discards the action's output (the screen shows the `+` line); an action whose output matters returns it through its own variable.

**The tag, confirmation and elevation rules in [SKILL.md](SKILL.md) hold, with these PowerShell forms.** Tags are the `Tags = @('...')` array on the `$SubCommands` row (`Tags = @()` when none), display text in the order written. A subcommand that needs the operator's agreement lists what will be affected, then calls `Confirm-OpsChange -Prompt '...' -Yes:$Yes` before it changes anything; without `-Yes` and without a terminal it exits `2`. `Invoke-Clean` in the skeleton is the worked example. A subcommand that needs Windows administrator calls `Assert-OpsAdmin` as its first line, so `-WhatIf` is not exempt; a non-admin run exits `2`, says to open PowerShell as administrator and prints `-> <script> <subcommand> <args>`. It never triggers UAC or relaunches; identity is probed through `Test-OpsAdmin`, which tests override. This whole-process check is deliberate where bash elevates per command with `as_root`: UAC elevation keeps the same user, profile and HKCU, and files written into the user's folders inherit the folder's ACL, so the root-owned-file problem bash avoids does not arise; Windows also cannot elevate one command inside a running process. Known limit: a standard user who types another administrator's credentials at the UAC prompt runs the script as that account. Suggesting the tags, the three-tags-per-row limit and migrating an old `[需確認]` row are the same as in SKILL.md. Prompts follow SKILL.md's **Asking the operator**, reason first, asked inside the step that uses the answer; a free value goes through `Read-OpsValue -Flag '-Dir' -Value $given [-Default] [-Check { ... }] -Prompt '...'`, which returns the value through the pipeline and registers the flag itself. The check block gets the value as `$args[0]` and outputs the reason when it fails, nothing when it passes. `Invoke-Hello` is the worked example.

**Step mode (`-Step`) is hand-written too.** `Write-OpsStep Title [note lines...]` prints the notes and stops only when `$script:StepMode` is set; the script body binds `-Step` into it at start-up, as it does `$script:HasPick`, because functions cannot see the script's `$PSBoundParameters`. The stop accepts Enter, `a` (run the rest without stopping, notes still printed) and `q` or end of input (summary, then exit `1`); anything else asks again, and there is no skip. Without a terminal `-Step` exits `2` before any step runs. It combines with `-WhatIf` and never replaces `Confirm-Ops`. Do not build the stop on `ShouldProcess`, `-Confirm` or `Set-PSDebug`: under `-NonInteractive` `ShouldProcess` throws at every step while the script still exits `0`, and `Set-PSDebug -Step` stops per line.

**Every step is re-runnable; the resume command depends on it.** When a run stops half-way (`q`, end of input, or a `[FAIL]` at the end), `Write-OpsResume` prints `-> <script> <subcommand> <original args> <added args>` through `Write-OpsLine`, the same host channel as `[PASS]` and the summary, never the success stream. The operator re-runs that line, so each step must converge on the system state: a step that is slow or cannot be redone checks the state first and calls `Write-OpsSkip` when the work is already done. A step's note lines are optional, 1-3 lines: what it changes, what a re-run does, what state the system is in if the run stops there. `Set-OpsRunCommand` records the original args from the script-level `$PSBoundParameters` (`Invoke-OpsCommand` calls it; `Command` and `Help` are left out), and `-Yes` appears only if the operator typed it, because a confirmation answered interactively must be asked again on the re-run. A value the subcommand asked for interactively is added with `Add-OpsResumeArg -Flag '-Pick' -Value $names`, so the printed line re-runs without asking again (`hello` does this for its picker; add it only on the interactive path, never when the flag was already bound).

**No terminal: look at stdin only, with `[Console]::IsInputRedirected`.** Never detect it by letting `Read-Host` fail — 5.1 and 7 fail differently. Read input with `[Console]::In.ReadLine()`; `$null` means end of input. No subcommand and no terminal: usage, exit `2`.

**Errors: `$ErrorActionPreference = 'Stop'` is a net, external programs need their own check.** It does not cover native commands, so check `$LASTEXITCODE` after each one (`Invoke-OpsRun` zeroes it before the action and throws when it is non-zero). Cmdlets that report failure by returning nothing need a check of their result: `New-Item -Force` silently does nothing when the parent path is a file, so the skeleton verifies the directory exists afterwards.

**Two channels: data in the pipeline, screen on the host.** A function's return value is data (`Select-OpsMulti` emits the picked numbers); menus, prompts, steps and results go through `Write-Host`. `Write-Host` is allowed here because it is the operator interface — PSScriptAnalyzer's `PSAvoidUsingWriteHost` aims at code that should return data but prints it. Suppress the rule once, at the top of the script, with a stated reason:

```powershell
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'operator interface; data goes through the pipeline')]
```

Colour uses `-ForegroundColor`, never ANSI escapes (5.1's console may not render them), and follows the same off-switches as bash: output redirected, `NO_COLOR` non-empty, `TERM=dumb`. Redirected means stdout here, where bash looks at stderr: under `-File`, `Write-Host` writes to the process's stdout. The meanings are SKILL.md's, through `Write-OpsTagged` (outcome labels) and `Write-OpsAsk` (the `?` line), but the colours are the bright `Red`, `Yellow`, `Green`, `Cyan` where bash uses the normal ones. That difference is deliberate: the 5.1 console window opens on dark blue `#012456`, where `DarkRed` drops to 1.4:1 and `DarkBlue` to 1.1:1; bash's normal colours are chosen for light themes, which that window rarely is. Do not "fix" one side to match the other.

**Exit codes match bash (`0` done, `1` failed or cancelled, `2` usage), with one gap.** An unknown subcommand is rejected by the `ValidateSet` binder before the script runs, so under `-File` it exits `1`, not `2`. Keep `ValidateSet` (it gives tab completion and `Get-Help` the list) and keep the `$SubCommands` table equal to it — a test compares them. Every usage error the script detects itself exits `2`.

**Help is comment-based, and for the operator.** `Get-Help ./script.ps1` reads the header block; `-Help` prints it through `Write-Usage`, which lays out the `Get-Help` object itself (usage line, synopsis, description, described parameters, examples) — raw `Get-Help -Detailed` output carries the CommonParameters boilerplate, REMARKS, runs of blank lines and trailing spaces, and Windows PowerShell 5.1 localises its section names. Keep `.SYNOPSIS`, `.DESCRIPTION` (behaviour and exit codes), one `.PARAMETER` per parameter and an `.EXAMPLE`. Notes for whoever edits the script (the ops-lib sync rule, the test seam, the BOM) go in plain `#` comments after `#>`, separated from it by a blank line: comment lines directly under `#>` are folded into the last `.EXAMPLE`. The tests check `-Help` shows none of them.

## Function map

| bash | PowerShell |
| --- | --- |
| `_is_tty` | `Test-OpsTty -Stream In\|Out` |
| `color_init` | `Test-OpsColor` |
| `_tagline`, `$ASK_MARK` | `Write-OpsTagged`, `Write-OpsAsk` |
| `die`, `die_with` | `Stop-OpsScript -Code -Title -Fix` |
| `confirm` | `Confirm-Ops` |
| `require_tty` | `Assert-OpsTty` |
| `step`, `pass`, `fail`, `warn`, `skip` | `Write-OpsStep`, `Write-OpsPass`, `Write-OpsFail`, `Write-OpsWarn`, `Write-OpsSkip` |
| `print_summary`, `finish` | `Write-OpsSummary`, `Complete-OpsRun` |
| `resume_arg` | `Add-OpsResumeArg -Flag -Value` (the rest of the resume command: `Set-OpsRunCommand`, `Write-OpsResume`) |
| `multiselect`, `--checked` | `Select-OpsMulti`, `-Checked` (cancel = no output; test with `@(...).Count`) |
| `pick_by_name` | `Resolve-OpsPick -Flag -Raw -Items` (ordinal, case-sensitive: `[Array]::IndexOf`, never `-eq` or `-contains`) |
| `select_one`, `--help-with usage` | `Select-OpsOne`, `-Help { Write-Usage }` (the last of `-Items` is the `0)` row; cancel = no output; test with `@(...).Count`; the help block's pipeline output is drawn on the host, so it never reaches the return value) |
| `pick_one_by_name` | `Resolve-OpsPickOne -Flag -Raw -Items` |
| `ask_value`, `--check fn` | `Read-OpsValue -Flag -Value -Default -Check -Prompt`, `-Check { ... }` (returns the value instead of setting `ASK_VALUE`: no subshell, so registering survives) |
| `run` | `Invoke-OpsRun -Display -Action` (throws on failure; the caller records it with `try`/`catch`) |
| `as_root`, `require_elevation` | none: the whole process is administrator, checked by `Assert-OpsAdmin` |
| `confirm_change`, `tag_cell`, `_is_root` | `Confirm-OpsChange`, `Format-OpsTagCol`, `Test-OpsAdmin` (tags as `Tags = @(...)` on the `$SubCommands` row; read it as `$row['Tags']`: under StrictMode `.Tags` throws on rows without the key) |

## Verifying what you wrote

Done when each step has run on both 5.1 and 7, or was skipped with a stated reason:

1. The parser reports zero errors and the first three bytes are `EF BB BF`.
2. PSScriptAnalyzer shows no findings beyond the suppressed `PSAvoidUsingWriteHost`. When the module is not installed, skip it and say so; installing it is the user's call.
3. Exercise it through `-WhatIf` and the `SKELETON_LIB=1` seam. Running a changing subcommand for real is the user's call.
4. `-File script.ps1 </dev/null` with no subcommand exits `2`; `-Help` exits `0`.
