# Make [20] cover every bash test and install the capability shape into domain.md (drift)

## Done when
- `scripts/check.sh` [20] turns red when any `tests/**/test-*.sh` is not called by `run_test` in `tests/test-tooling.sh`. Verify it: drop in an unwired dummy `tests/scripts/test-dummy.sh`, see red, then remove it. It is no longer limited to the three hardcoded names.
- `docs/agents/domain.md` carries the full text of `skills/core/setup-skills/capability-shape.md`, as the section `## Capability 檔形狀`.
- `scripts/check.sh` enforces that verbatim copy the same way [30] does for `docs-classification.md` (CR-stripped substring match).
- The `Guard hooks 保留…` sentence in `docs/agents/domain.md` is replaced by a pointer to `hooks/HOOKS.md`.
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at 5a596b5.

C2 (verdict 文件對):
- `CLAUDE.md` §不變量 「`check.sh` [20] 強制：…`test-tooling.sh` 接了每一個 bash 測試」
- `scripts/check.sh` [20] — `for t in test-issues-check test-truth-map-check test-ops-script-skeleton; do`. A fourth unwired bash test passes unnoticed.

C6 (verdict 文件對):
- `docs/capabilities/truth-map.md` PR-TRUTH-14 「`/setup-skills` 把 capability 檔形狀…寫進目標專案的 `docs/agents/domain.md`；`to-architecture`、`frontend-spec`、`implement`、`bootstrap-truth` 從那裡讀」
- `docs/agents/domain.md` has only `## 現行文件與歷史文件`. `skills/core/setup-skills/SKILL.md` installs both sections.

K18 文件快取資訊 (verdict 刪):
- `docs/agents/domain.md` 「Guard hooks 保留 `.claude/settings.json` 已有的 `hooks/guard-git.sh`、`hooks/guard-secrets.sh` 與 `hooks/guard-penpot.sh` 掛載」
- The owners are `.claude/settings.json` and `hooks/HOOKS.md`. The copy is already incomplete: `guard-private-terms.sh` and `check-on-stop.sh` are mounted too.

## Blocked by
Blocked by: ISSUE-002-capability-shape-optional-spec-sections.md (the shape text copied into domain.md must already include the omission rule)

## Notes
- [20] has to exclude the PowerShell test: it only looks at `*.sh`, and the `.ps1` stays Windows-only.
- If the new verbatim check gets its own number, add its line to `CLAUDE.md` §不變量. Keep it to one pointer-style clause, consistent with ISSUE-001's cuts.
- Do the K18 cut in its own fact-neutral cut-commit.
- Adjudicated bullets for the closing commit(s):
  - Adjudicated 文件對: CLAUDE.md §不變量 vs check.sh [20] — every bash test must be wired into test-tooling.sh
  - Adjudicated 文件對: truth-map.md PR-TRUTH-14 vs docs/agents/domain.md — this repo installs the capability shape too
  - Adjudicated 刪: docs/agents/domain.md Guard hooks list — owner is .claude/settings.json and hooks/HOOKS.md
