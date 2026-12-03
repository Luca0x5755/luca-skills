# Correct the Stop hook claim and cut remaining check.sh copies from CLAUDE.md (drift)

## Done when
- `CLAUDE.md` §不變量, the header comment of `scripts/check.sh`, and its [20] comment no longer say 「Stop hook 每次都跑它」. They say what `hooks/check-on-stop.sh` does: it runs `check.sh` when the invariant surface has uncommitted changes. A pointer to `hooks/HOOKS.md` is enough.
- The check details of [21], [22], [33], [35] and [36] in `CLAUDE.md` §不變量 are replaced by pointers to those `check.sh` blocks. The reason clauses stay: 「改標題就同步改連結」 and 「〈寫技能〉模型觸發提交通則裡 git-merge 多出的那幾條靠它守住」.
- `CLAUDE.md` §repo 內容的邊界 no longer names `~/.claude/private-terms.txt`. 「名單放 repo 外」 stays, with a pointer to `check.sh` [19].
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at aa59e2a.

C1 (verdict 程式碼對):
- `CLAUDE.md` §不變量 「`check.sh` 只放靜態不變量（Stop hook 每次都跑它）」. `scripts/check.sh` header and [20] comment say 「Stop hook 每次都跑它」 too.
- `hooks/check-on-stop.sh` — `git status --porcelain -- skills .claude-plugin README.md package.json … | grep -q . || exit 0`. `hooks/HOOKS.md` §check-on-stop.sh 「hook 只在該表面有未提交變更時才觸發」.

文件快取資訊 (verdict 刪):
- K1 `CLAUDE.md` §不變量: the [21] anchor rule, [22] 「虛線 `draft` class 與所在桶一致…」, [33] 「不出現 `git push`、有 `git merge --abort`…」, [35] 「不帶 `disable-model-invocation`、有 `git commit -F` 與 `git switch -c`…」, [36] 「⚡ 與 frontmatter…一致」. The owner is the `scripts/check.sh` block for each. The same paragraph already says 「此處不重述」.
- K2 `CLAUDE.md` §repo 內容的邊界 「名單放 repo 外（`~/.claude/private-terms.txt`）」. The owner is `scripts/check.sh` [19] `terms_file=${PRIVATE_TERMS_FILE:-$HOME/.claude/private-terms.txt}`.

## Blocked by
Blocked by: none

## Notes
- C1 is a fact change. K1 and K2 are a fact-neutral cut-commit. Use separate commits.
- Load `/writing-for-agents` before editing `CLAUDE.md` (repo rule).
- Adjudicated bullets:
  - Adjudicated 程式碼對: CLAUDE.md §不變量 and check.sh comments vs check-on-stop.sh — the Stop hook runs check.sh only when the invariant surface changed
  - Adjudicated 刪: CLAUDE.md §不變量 [21]/[22]/[33]/[35]/[36] details — owner is the check.sh blocks
  - Adjudicated 刪: CLAUDE.md §repo 內容的邊界 private-terms path — owner is check.sh [19]
