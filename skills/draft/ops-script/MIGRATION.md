# Syncing an Older ops-lib Copy

Read when an existing script carries an ops-lib version older than the skeleton's (`grep -rn "BEGIN ops-lib"`). Copy the block from the skeleton, then do the steps of every version between the copy's and the skeleton's, in the same change. A version not listed needs only the block copied.

**Every sync, whatever the version:** copy the dispatcher too — every function between `END ops-lib` and the first subcommand (bash `cmd_hello`, PowerShell `Invoke-Hello`), keeping the script's own subcommand table (PowerShell `$SubCommands`). A dispatcher fix carries no version number, so a copy with the current block can still hold an old dispatcher. Then run the script once: a bash `#/` row whose tags are out of vocabulary order exits `1` naming the row and its correct order; reorder it.

## To v9

Rewrite every old `[需確認]` row into subcommand tags, deciding them as [TAGS.md](TAGS.md) says. `[需確認]` is not a legal tag; no compatibility layer reads it.

## To v10

The menu ends with the `0)` help row, so a test that scrapes subcommand rows off the screen matches `^ +[1-9][0-9]*\) `.

## To v11

Syncing a bash script to v11 also copies the dispatcher functions that sit outside the block (`_is_root`, `has_tag`, `require_elevation`, `run_command`, `run`, `as_root`). In the same change, wrap every root command of a `提權` subcommand in `as_root`, and move any schedule that ran `sudo <script> ...` to the operator's crontab with NOPASSWD for those commands.
