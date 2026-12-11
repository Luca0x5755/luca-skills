# Ops Script in PowerShell

Every rule in [SKILL.md](SKILL.md) holds here, through the function map below; this file carries only what PowerShell does differently. Start from [skeleton.ps1](skeleton.ps1); its ops-lib block shares the bash block's version number. The test seam is `SKELETON_LIB=1` (rename it per script). Flags map as `--dry-run` → `-WhatIf`, `-y` → `-Yes`, `--help` → `-Help`, `--step` → `-Step`, `--pick` → `-Pick`.

## Rules

**Encoding: UTF-8 with BOM.** Windows PowerShell 5.1 reads a BOM-less file in the ANSI code page, so non-ASCII text fails to parse on a Chinese-locale machine while passing on a UTF-8 developer box. Most tools write no BOM: check the first three bytes are `EF BB BF`.

**Runs on both 5.1 (`powershell.exe`) and PowerShell 7 (`pwsh`).** Stay inside the 5.1 language: no ternary, no `??`, no `&&`/`||`, no `$PSStyle`.

**Confirmation is hand-written, default No.** The built-in `-Confirm` prompt and `ShouldContinue` proceed on Enter; `-Confirm` is not this project's confirmation path. `SupportsShouldProcess` exists only for `-WhatIf`: `Invoke-OpsRun` prints the command, then asks `$PSCmdlet.ShouldProcess`, and discards the action's output — return what matters through a variable.

**Elevation is whole-process.** A subcommand needing administrator calls `Assert-OpsAdmin` as its first line: a non-admin run exits `2` before any change, `-WhatIf` included; it never triggers UAC or relaunches. This whole-process check is deliberate where bash elevates per command: UAC keeps the same user, profile and HKCU, files in the user's folders inherit the folder's ACL, and Windows cannot elevate one command inside a running process. Known limit: typing another administrator's credentials at UAC runs the script as that account.

**Step mode is hand-written.** The script body binds `-Step` into `$script:StepMode` at start-up, as it does `$script:HasPick`, because functions cannot see the script's `$PSBoundParameters`. Never build the pause on `ShouldProcess`, `-Confirm` or `Set-PSDebug`: under `-NonInteractive` `ShouldProcess` throws at every step while the script exits `0`, and `Set-PSDebug -Step` stops per line.

**Resuming.** `Write-OpsResume` prints through `Write-OpsLine`, the host channel, never the success stream. `Set-OpsRunCommand` records the script-level `$PSBoundParameters`. Call `Add-OpsResumeArg` only on the interactive path, never when the flag was already bound.

**No terminal means `[Console]::IsInputRedirected`.** Read with `[Console]::In.ReadLine()` (`$null` is end of input); never detect it by letting `Read-Host` fail — 5.1 and 7 fail differently.

**`$ErrorActionPreference = 'Stop'` misses native commands**: check `$LASTEXITCODE` after each (`Invoke-OpsRun` does). Check results of cmdlets that fail by returning nothing: `New-Item -Force` silently does nothing when the parent is a file.

**Data in the pipeline, screen on the host.** Return values are data; menus, prompts and results go through `Write-Host`, the operator interface. Suppress PSScriptAnalyzer once, at the top:

```powershell
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '',
    Justification = 'operator interface; data goes through the pipeline')]
```

**Colour** uses `-ForegroundColor`, never ANSI escapes, and turns off when stdout is redirected (under `-File`, `Write-Host` writes to stdout). The colours are the bright `Red`, `Yellow`, `Green`, `Cyan`: the 5.1 console opens on dark blue `#012456`, where `DarkRed` drops to 1.4:1. Do not "fix" one side to match the other.

**Exit codes match bash, with one gap**: an unknown subcommand is rejected by `ValidateSet` before the script runs, so it exits `1`. Keep `ValidateSet` (tab completion, `Get-Help`) equal to the `$SubCommands` table; a test compares them.

**Help is comment-based.** `-Help` prints the header through `Write-Usage`, which lays out the `Get-Help` object; raw `Get-Help -Detailed` adds boilerplate, and 5.1 localises section names. Keep `.SYNOPSIS`, `.DESCRIPTION` (behaviour and exit codes), one `.PARAMETER` per parameter (subcommand caveats as `<name>：…`; `-WhatIf` has none, so note it under `.PARAMETER Command`) and an `.EXAMPLE`. Editor notes go in `#` comments after `#>` and a blank line: comments directly under `#>` fold into the last `.EXAMPLE`.

## Function map

| bash | PowerShell |
| --- | --- |
| `_is_tty`, `color_init` | `Test-OpsTty -Stream In\|Out`, `Test-OpsColor` |
| `_tagline`, `$ASK_MARK` | `Write-OpsTagged`, `Write-OpsAsk` |
| `die`, `die_with` | `Stop-OpsScript -Code -Title -Fix` |
| `confirm`, `confirm_change` | `Confirm-Ops`, `Confirm-OpsChange -Prompt -Yes:$Yes` |
| `require_tty` | `Assert-OpsTty` |
| `step`, `pass`, `fail`, `warn`, `skip` | `Write-OpsStep`, `Write-OpsPass`, `Write-OpsFail`, `Write-OpsWarn`, `Write-OpsSkip` |
| `print_summary`, `finish` | `Write-OpsSummary`, `Complete-OpsRun` |
| `resume_arg` | `Add-OpsResumeArg -Flag -Value` |
| `multiselect`, `--checked` | `Select-OpsMulti`, `-Checked` (cancel = no output; test with `@(...).Count`) |
| `select_one`, `--help-with usage` | `Select-OpsOne`, `-Help { Write-Usage }` (same cancel) |
| `pick_by_name`, `pick_one_by_name` | `Resolve-OpsPick`, `Resolve-OpsPickOne -Flag -Raw -Items` (case-sensitive: `[Array]::IndexOf`, never `-eq` or `-contains`) |
| `ask_value`, `--check fn` | `Read-OpsValue -Flag -Value -Default -Check -Prompt`; the check block gets `$args[0]` and outputs the reason on failure; the value returns through the pipeline |
| `run` | `Invoke-OpsRun -Display -Action` (throws; record with `try`/`catch`) |
| `as_root`, `require_elevation`, `_is_root` | `Assert-OpsAdmin`, `Test-OpsAdmin` |
| tags in the `#/` row, `tag_cell` | `Tags = @(...)` on the `$SubCommands` row, `Format-OpsTagCol`; read `$row['Tags']` (`.Tags` throws under StrictMode) |

## Verifying what you wrote

Done when each step has run on both 5.1 and 7, or was skipped with a stated reason:

1. `[System.Management.Automation.Language.Parser]::ParseFile` reports zero errors; the first three bytes are `EF BB BF`.
2. PSScriptAnalyzer shows nothing beyond the suppressed `PSAvoidUsingWriteHost`. Not installed: skip and say so.
3. Exercise it through `-WhatIf` and the `SKELETON_LIB=1` seam. Running a changing subcommand for real is the user's call.
4. `-File script.ps1 </dev/null` with no subcommand exits `2`; `-Help` exits `0`.
