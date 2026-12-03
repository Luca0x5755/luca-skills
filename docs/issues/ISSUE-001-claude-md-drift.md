# Fix the test paths in CLAUDE.md and cut its copies of check.sh details (drift)

## Done when
- `CLAUDE.md` §不變量 no longer names `scripts/test-issues-check.sh` or `scripts/test-truth-map-check.sh`; every test path it names exists.
- The per-check mechanical details of [12]–[18] and [20] (file lists, item counts, line limits, grep targets, the `windows.yml` `shell: bash`／`run:` rules) are replaced by one pointer to the `echo` headings in `scripts/check.sh`.
- The test-number map ([25]–[28]) is replaced by a pointer to the header of `tests/test-tooling.sh`.
- Policy sentences and their reasons stay: "PowerShell 測試只在 Windows 跑", "`test-tooling.sh` 接了每一個 bash 測試", and "入口與測試混在一層，找腳本的人要在一堆 `test-*` 裡翻".
- `bash scripts/check.sh` is green.

## Context
drift — found by /audit-truth at 5a596b5.

Contradiction (verdict 程式碼對):
- `CLAUDE.md` §不變量 「它們的行為測試（`scripts/test-issues-check.sh`、`scripts/test-truth-map-check.sh`）是 `test-tooling.sh` 的 [25]、[26]」
- `scripts/check.sh` [29] 「`scripts/`、`hooks/` 頂層不得有 `test-*`」; the files actually live at `tests/scripts/test-issues-check.sh` and `tests/scripts/test-truth-map-check.sh`.

文件快取資訊 (verdict 刪):
- K1 `CLAUDE.md` §不變量 [14] 「五部分齊…不超過 150 行、Section F／G 細節在 `CHECKS.md`」, [16] 「恰好四項（Story、Dominant region、Promise IDs、Boards）…」, [20] 「不得有 `shell: bash` 或以 `bash` 開頭的 `run:`」, and the rest of the [12]–[18] item lists. The owner is `scripts/check.sh`, in each numbered block and its `echo` heading.
- K2 `CLAUDE.md` §不變量 「是 `test-tooling.sh` 的 [25]、[26]，ops-script 骨架測試是 [27]（`test-tooling.sh`）與 [28]（Windows CI）」. The owner is the header of `tests/test-tooling.sh`: 「[8]、[11]、[25]–[27] 住這裡…[28] 骨架測試由 CI 的 windows.yml 跑」.

## Blocked by
Blocked by: none

## Notes
- Fix the paths first in their own fact commit. Then do the cuts in a fact-neutral cut-commit: words removed, no fact changed. If K1 deletes the sentence that holds the wrong paths, a single cut-commit covers both, and its body still carries both bullets below.
- Do not cut "test-tooling.sh 接了每一個 bash 測試": ISSUE-003 makes [20] actually enforce it (verdict 文件對).
- Load `/writing-for-agents` before editing `CLAUDE.md` (repo rule).
- Adjudicated bullets for the closing commit:
  - Adjudicated 程式碼對: CLAUDE.md §不變量 vs check.sh [29] — behaviour tests live in tests/scripts/, not scripts/
  - Adjudicated 刪: CLAUDE.md §不變量 [12]–[18]/[20] mechanical details — owner is check.sh blocks and echo headings
  - Adjudicated 刪: CLAUDE.md §不變量 test-number map [25]–[28] — owner is tests/test-tooling.sh header
