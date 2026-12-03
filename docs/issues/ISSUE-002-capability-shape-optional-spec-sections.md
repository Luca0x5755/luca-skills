# Let capability files omit 規格章節 when the project has no 合訂本 (drift)

## Done when
- `skills/core/setup-skills/capability-shape.md` states that `## 規格章節` is omitted when the project has neither `docs/03_architecture_design.md` nor `docs/05_frontend_spec.md`.
- The five capability files in this repo (`docs/capabilities/{current-docs,installer,issue-tracker,ops-script,truth-map}.md`) conform to the shape without change.
- `skills/core/setup-skills/check-truth-map.sh` still passes its tests (`tests/scripts/test-truth-map-check.sh`). Add a case for a capability file with no `## 規格章節` in a repo without 合訂本, if one is not already covered.
- `bash scripts/check.sh` is green, including [14].

## Context
drift — found by /audit-truth at 5a596b5. Verdict: capability 檔對 (doc ↔ doc).

- `skills/core/setup-skills/capability-shape.md` 「檔案依序由五部分組成」: part 3 is `## 規格章節`, and only `## 驗證` is marked 「選用」.
- All five files in `docs/capabilities/` have only `## Promises` and `## 驗證`. This repo has no 合訂本, so the section would always be empty.

## Blocked by
Blocked by: none

## Notes
- [14] greps `capability-shape.md` for fixed strings (`'## 規格章節'`, the entry format, both 合訂本 paths). Keep them.
- Adjudicated bullet for the closing commit:
  - Adjudicated capability 檔對: capability-shape.md part 3 vs docs/capabilities/*.md — 規格章節 is omitted when no 合訂本 exists
