# Cut HOOKS.md copies of CLAUDE.md and guard-git's version-file list (drift)

## Done when
- `hooks/HOOKS.md`:
  - The intro sentence 「技能裡的禁令是模型自律，hook 是機器強制 — 兩者同構，後者不會忘。」 is cut, and so is the 〈原則〉 sentence 「確定性檢查優先、訊息帶「擋了什麼＋為什麼＋正確做法」、少而必然…」. Both point at `CLAUDE.md` §Hooks.
  - The three-way alignment sentence points at `scripts/check.sh` [10] instead of restating it.
  - §guard-git.sh 發布例外 no longer lists the version files. It points at `release_bump()` in `hooks/guard-git.sh`, and 「其他版本格式須先擴充護欄與測試」 stays.
- This is one fact-neutral cut-commit.
- `bash scripts/check.sh` is green, [10] included.

## Context
drift — found by /audit-truth at aa59e2a. 文件快取資訊, verdicts 刪.

- K8: the `hooks/HOOKS.md` intro and 〈原則〉 sentences quoted above. The owner is `CLAUDE.md` §Hooks, which holds the same sentences verbatim.
- K9: `hooks/HOOKS.md` §guard-git.sh 發布例外 「只含既有 package.json、.claude-plugin/plugin.json、pyproject.toml、Cargo.toml 或 *.csproj 的版本行替換」. The owner is `hooks/guard-git.sh` `release_bump()`, in its `case "$path" in …` block.

## Blocked by
Blocked by: none

## Notes
- `check.sh` [10] checks the `## <name>.sh` headings. Keep them.
- Adjudicated bullets:
  - Adjudicated 刪: HOOKS.md intro and 原則 sentences — owner is CLAUDE.md §Hooks
  - Adjudicated 刪: HOOKS.md §guard-git.sh 發布例外 version-file list — owner is guard-git.sh release_bump()
