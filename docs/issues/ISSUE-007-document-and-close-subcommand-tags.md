# 寫齊子命令標籤的文件並收尾規格

## Done when

- `skills/draft/ops-script/TAGS.md` 列出十個標籤，各附類別、判準、英文對照，另列落選詞與理由（PR-OPS-25）。判準與落選理由取自 ADR 0004。
- `SKILL.md` 與 `POWERSHELL.md` 以相對連結指向 `TAGS.md`、不重列判準；寫明判斷流程（PR-OPS-41）、`[需確認]` 遷移規則（PR-OPS-42）、每行最多三個標籤且程式不檢查（PR-OPS-47）；原本描述 `[需確認]` 的規則改寫。`SKILL.md` 不超過約 150 行。
- `GLOSSARY.md` 刪除〈需確認〉，〈逐步模式〉改為不取代後果標籤的確認；骨架、`manage.*`、`GLOSSARY.md` 不再出現 `[需確認]` 與〈需確認〉（PR-OPS-43），`SKILL.md`、`POWERSHELL.md` 只在遷移規則裡提到它。
- `docs/capabilities/ops-script.md`：PR-OPS-08 改措辭；PR-OPS-16 標 `retired：由 PR-OPS-44 取代`；收入 PR-OPS-21～47；〈驗證〉補上新 promise 的對應（PR-OPS-45）。
- ADR 0004 的 `Status` 改為 `Accepted`。
- `git rm` 規格 `docs/issues/ISSUE-001-ops-script-subcommand-tags.md` 與本票。
- `bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；理由：ADR 0004。程式與測試已在 ISSUE-002～006 完成，這張只動文件與真相層。

## Blocked by

Blocked by: ISSUE-006-migrate-manage-to-subcommand-tags.md

## Notes

- 改 `SKILL.md`、`POWERSHELL.md` 前先載入 `/writing-for-agents`（`CLAUDE.md`〈寫技能〉的規則）；內文用英文。
- `docs/capabilities/ops-script.md` 與 `GLOSSARY.md` 是現行文件：不寫票號、日期或「曾經 X 後改 Y」；規格裡 PR-OPS-08 的括號附註不要搬過去。
- `TAGS.md` 是詞彙表唯一的出處；`GLOSSARY.md` 只定義概念，不列十個詞。
