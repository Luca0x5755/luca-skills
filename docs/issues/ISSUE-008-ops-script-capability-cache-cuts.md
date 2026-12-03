# Cut ops-script.md's copies of the tag list, version number and workflow paths (drift)

## Done when
In `docs/capabilities/ops-script.md`, the cuts below are made in a fact-neutral cut-commit. Promise IDs are unchanged, because only derivable fragments go. `bash scripts/check.sh` is green, and `tests/scripts/test-ops-script-skeleton.sh` still passes if it greps this file.

## Context
drift — 文件快取資訊 found by /audit-truth at 5a596b5.

- K13 (刪) PR-OPS-22 「後果標籤在前（停機、重啟、覆寫、刪資料、斷線、計費、對外），前提標籤在後（提權、連網、跨機）」. Owner: `skeleton.sh` `TAG_VOCAB=(…)`, `skeleton.ps1` `$TagVocab`, `skills/draft/ops-script/TAGS.md`. Drop the parenthesised word lists; keep the ordering rule.
- K14 (刪) PR-OPS-44 「ops-lib 區段都標 v12」. Owner: the `BEGIN ops-lib v12` markers in `skeleton.*` and `manage.*`. Rewrite as "all carry the same version and are byte-identical".
- K15 (刪) PR-OPS-54 path list 「`scripts/`、`tests/scripts/`、`skills/*/ops-script/`、`.github/workflows/`」 and 「以 `SKELETON_TEST_SHELL` 拆成平行 job」. Owner: `.github/workflows/windows.yml` `on.pull_request.paths` and its matrix. Keep the promise "Windows job only, no bash".
- K16 (留) the opening 現況 paragraph 「bash 版只讓需要 root 的那幾行經 `sudo` 執行…PowerShell 版維持整個行程為系統管理員」, which restates ADR 0005. It stays: 現況 is part 1 of the capability shape.

## Blocked by
Blocked by: none

## Notes
- Adjudicated bullets for the closing commit:
  - Adjudicated 刪: ops-script.md PR-OPS-22 tag word lists — owner is skeleton TAG_VOCAB and TAGS.md
  - Adjudicated 刪: ops-script.md PR-OPS-44 literal v12 — owner is the ops-lib BEGIN markers
  - Adjudicated 刪: ops-script.md PR-OPS-54 workflow paths and matrix — owner is .github/workflows/windows.yml
  - Adjudicated 留: ops-script.md 現況 paragraph restating ADR 0005 — 現況 is a required part of the capability shape
