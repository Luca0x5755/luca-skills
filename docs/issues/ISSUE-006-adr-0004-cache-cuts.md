# Cut ADR 0004's copies of the tag list and confirm behaviour (drift)

## Done when
In `docs/adr/0004-ops-script-subcommands-carry-closed-vocabulary-tags-that-drive-confirmation.md`, the cuts below are made and pointed at their owners in a fact-neutral cut-commit. The decision and the rejected alternatives stay. `bash scripts/check.sh` is green.

## Context
drift — 文件快取資訊 found by /audit-truth at 5a596b5. All verdicts are 刪.

- K10 〈決定〉 「詞彙表十個詞：**後果標籤**停機、重啟、覆寫、刪資料、斷線、計費、對外；**前提標籤**提權、連網、跨機」. Owner: `skills/draft/ops-script/TAGS.md`; the ADR itself says the criteria 「只住 `ops-script` 的 `TAGS.md`」. Keep the admission threshold and the count (十個).
- K11 〈決定〉 「有 `-y` 通過、沒有終端機結束碼 2…`run`…拒絕執行，結束碼 1；`--dry-run` 不受限」. Owner: `docs/capabilities/ops-script.md` PR-OPS-26～30; `skeleton.sh` `confirm_tags`, `run`.

## Blocked by
Blocked by: none

## Notes
- Adjudicated bullets for the closing commit:
  - Adjudicated 刪: ADR 0004 〈決定〉 ten-word tag list — owner is ops-script TAGS.md
  - Adjudicated 刪: ADR 0004 〈決定〉 confirm_tags exit codes — owner is ops-script.md PR-OPS-26～30
