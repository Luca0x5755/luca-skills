# Bring hooks/HOOKS.md in line with the guards and current-doc rules (drift)

## Done when
- §guard-git.sh「擋」 also lists `git commit -n` (alias of `--no-verify`), `--message`, and `--trailer`.
- §check-on-stop.sh「擋」 says that the hook *fires* only when the invariant surface has uncommitted changes. It no longer says 「`check.sh` 只檢查這個表面」.
- No 「為什麼」 line carries a work date, or a before/after story such as 「本來是…升格為」. The reasons stay, for example 「散文擋不住」.
- Each 「事件」 line keeps the event name (PreToolUse／Stop) and drops the matcher string.
- `bash scripts/check.sh` is green ([10] three-way alignment).

## Context
drift — found by /audit-truth at 5a596b5.

- C3 (verdict 程式碼對): `hooks/HOOKS.md` §guard-git.sh「擋」 「`--no-verify`…`-m` 內嵌訊息（要 `-F` 檔案）」 vs `hooks/guard-git.sh` — `(--no-verify|-n)`, `(-[^-[:space:]FCct]*m|--message|--trailer)`.
- C4 (verdict 程式碼對): `hooks/HOOKS.md` §check-on-stop.sh「擋」 「`check.sh` 只檢查這個表面」 vs `scripts/check.sh` [10], [19], [29], which check beyond that surface. `hooks/check-on-stop.sh` narrows only its trigger: `git status --porcelain -- skills .claude-plugin README.md package.json`.
- C5 (verdict domain.md 對): `hooks/HOOKS.md` §guard-git.sh「為什麼」 「2026-09-04 實測…本來是 `/git-commit` 的散文…升格為機器強制」 and §guard-secrets.sh「為什麼」 「2026-08-11 實測散文擋不住」 vs `docs/agents/domain.md` §現行文件與歷史文件 「現行文件不寫…工作日期、遷移紀錄與教訓，也不寫『曾經 X 後改 Y』」. HOOKS.md is the live hook map (`CLAUDE.md` §Hooks), so it is a current doc.
- K19 文件快取資訊 (verdict 刪): the matcher strings `matcher: Bash` and `` `mcp__penpot__execute_code|mcp__penpot__export_shape` `` on the 「事件」 lines. The owner is the `hooks` block in `.claude/settings.json`. The event name stays: `CLAUDE.md` §Hooks requires the map to say which event each hook is on.

## Blocked by
Blocked by: none

## Notes
- C3/C4/C5 are fact changes. K19 is a fact-neutral cut. Use separate commits.
- Adjudicated bullets for the closing commit(s):
  - Adjudicated 程式碼對: HOOKS.md §guard-git.sh vs guard-git.sh — -n, --message and --trailer are blocked too
  - Adjudicated 程式碼對: HOOKS.md §check-on-stop.sh vs check.sh [10]/[19]/[29] — the hook's trigger is narrow, check.sh is not
  - Adjudicated domain.md 對: HOOKS.md 「為什麼」 dates vs domain.md §現行文件與歷史文件 — HOOKS.md is a current doc
  - Adjudicated 刪: HOOKS.md 「事件」 matcher strings — owner is .claude/settings.json
