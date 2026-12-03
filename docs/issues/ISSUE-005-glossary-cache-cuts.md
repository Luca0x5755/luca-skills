# Cut GLOSSARY.md's copies of rules owned elsewhere (drift)

## Done when
Each listed fragment is cut and replaced by a pointer to its owner, in a fact-neutral cut-commit. Definitions and _Avoid_ lines stay. `bash scripts/check.sh` is green.

## Context
drift — 文件快取資訊 found by /audit-truth at 5a596b5. All verdicts are 刪.

- K3 **能力標記** 「沒有標記的 `###` 繼承父 `##` 的能力，`共用` 不往下繼承…兩邊由檢查腳本比對」. Owner: `docs/capabilities/truth-map.md` PR-TRUTH-07, 08.
- K4 **承諾** 「只改措辭沿用原 ID；意思改了…就發新 ID」 and 「內文只住在 capability 檔的 `## Promises`（`<ID> — <行為>`…）」. Owner: `docs/capabilities/truth-map.md` PR-TRUTH-09, 11.
- K5 **Board 匯出圖** 「存在 `$(git rev-parse --git-common-dir)/board-exports/<board 名稱>.png`，同名覆蓋、不進 git、所有 worktree 共用」. Owner: `skills/core/frontend-spec/PAGE-BRIEF.md` §After the last board; `receive-board.py` `OUT = Path(common) / "board-exports"`. Keep 「與 board 不一致時以 board 為準」.
- K6 **遠端議題** routing criteria 「預期需要多個 PR、合併後還有維護或驗收…」 and 「同一份規格的票不跨兩邊」. Owner: `docs/agents/issue-tracker.md` §分流判準. Keep 「外來議題（`/triage`）與 `/wayfinder` 的 map 固定走這裡」.
- K7 **子命令標籤** 「每行最多三個」. Owner: `skills/draft/ops-script/SKILL.md` §Subcommand tags 「at most three per row」.
- K8 **繼續指令** composition and trigger details 「子命令名、操作者原本給的參數…從不自動加 `-y`」. Owner: `docs/capabilities/ops-script.md` PR-OPS-11, 12.
- K9 **現行文件** ban list 「不寫票號、議題編號、工作日期、遷移紀錄、教訓或『曾經 X 後改 Y』」. Owner: `docs/agents/domain.md` §現行文件與歷史文件. The classification itself stays: what is current vs historical, and what belongs to each.

## Blocked by
Blocked by: none

## Notes
- Do not change any fact; words removed only.
- Adjudicated bullets for the closing commit:
  - Adjudicated 刪: GLOSSARY.md 能力標記 inheritance rules — owner is truth-map.md PR-TRUTH-07/08
  - Adjudicated 刪: GLOSSARY.md 承諾 ID and line-format rules — owner is truth-map.md PR-TRUTH-09/11
  - Adjudicated 刪: GLOSSARY.md Board 匯出圖 storage path — owner is frontend-spec PAGE-BRIEF.md and receive-board.py
  - Adjudicated 刪: GLOSSARY.md 遠端議題 routing criteria — owner is docs/agents/issue-tracker.md §分流判準
  - Adjudicated 刪: GLOSSARY.md 子命令標籤 three-per-row limit — owner is ops-script SKILL.md
  - Adjudicated 刪: GLOSSARY.md 繼續指令 composition details — owner is ops-script.md PR-OPS-11/12
  - Adjudicated 刪: GLOSSARY.md 現行文件 ban list — owner is docs/agents/domain.md
