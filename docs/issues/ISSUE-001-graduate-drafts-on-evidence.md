# draft 畢業改看證據，不看天數

Blocked by: none

## Why

畢業條件寫著「用兩週」，但每次畢業時早已滿足，沒擋過任何一次，還讓人以為時間到就能畢業。證據該記進的 `draft-graduation-ledger.md` 也沒人寫：最近畢業的 6 個技能，帳本一筆都沒有，證據都在畢業 PR 裡。

## Scope

- `CLAUDE.md`〈新增技能〉畢業流程第 2 步，換成：

  > 2. 用到有證據，不看天數：真實使用中觸發過且做對事，內容在真實情境下改過至少一輪。證據寫進畢業 PR。從來沒被觸發 → `description` 的觸發語句寫壞了。觸發了但做錯事 → 該鎖成使用者觸發。模型觸發的技能可加跑觸發評測（`claude plugin eval --ablation none --no-publish --model <ID>`，題組放 repo 外），用來判斷 `description` 有沒有寫壞；它是訊號、不是門檻，不能頂替真實觸發。畢業與否由使用者判斷。

- `README.md`〈試用中（draft）〉說明段：「用滿試用期、內容修過至少一輪」換成「有真實使用的證據、內容修過至少一輪」。標題不動。
- 刪除 `draft-graduation-ledger.md`。
- `docs/capabilities/current-docs.md`：移入下列承諾，並在〈驗證〉註明靠 review。
- PR 內文帶上〈PR 內文要帶的事實〉。

## Promises

PR-DOCS-32 — draft 的畢業判準以 `CLAUDE.md`〈新增技能〉為準，不以天數為條件；`README.md` 只留一句摘要，兩者說法一致。
PR-DOCS-33 — draft 的畢業證據寫在畢業 PR 內文；repo 裡沒有畢業帳本。
PR-DOCS-34 — `CLAUDE.md` 寫明觸發評測只用於模型觸發的技能、是訊號不是門檻、不能頂替真實觸發；所列指令帶 `--ablation none`、`--no-publish` 與 `--model`。

## PR 內文要帶的事實

觸發評測（2026-12-29，WSL，Claude Code 2.1.358，`--ablation none --no-publish`，模型未記錄（當時的 Claude Code 預設），估價合計約 $18.55）：

- ops-script（一題，各 10 次）：#100 之前的 description 10/10、現行 10/10、換成無關內容 0/10。這些數字由使用者提供，原始結果檔沒找到。只能說明評測分得出「相關」與「完全無關」，而且沒有重現 2026-11-20 的漏觸發；不能說漏觸發與 description 無關。
- git-merge（各題 3 次）：該觸發 10/10、誤觸 0/10。
- svg-palette（各題 3 次）：該觸發 8/8、誤觸 0/4、交給 diagram 1/4。

未驗證：

- 評測不載入 `CLAUDE.md`、`GLOSSARY.md`，量不到詞彙表或錨定造成的漏觸發。
- 「交給 diagram」沒過的 3 題，期望答案疑似有誤：diagram 規定泳道圖與里程碑用 Mermaid，本來就不載入 svg-palette。未重跑。
- 帳本刪除前仍未結的項目：目標專案手動走分層四步後，bootstrap-truth 補分層段；audit-truth 轉接模式首戰後修訂；兩處 `HOOKS.md` 活過後，修訂 `/writing-hooks`。

## Out of scope

- 不加 `check.sh` 區塊、不接 CI、不設通過率門檻：小樣本只分得出黑白，而且評測要呼叫模型。
- 題組與結果不進 repo，也不寫 `scripts/eval.sh`：題組會跟著技能被安裝，結果是一次性產物。
- 不改 ops-script、git-merge、svg-palette、diagram 的 `SKILL.md`：這次的數字沒有顯示需要改。
- 不修評測工具包：它在 repo 外。

## Decisions

- 刪除帳本。否決「保留並要求逐筆記」：那是用一條沒人執行的規則換掉另一條，而且帳本不屬於歷史文件的定義（git 歷史與 PR 內文）。代價：有觸發、但沒引發修改的紀錄不會留下。
- 評測不能頂替真實觸發。否決「評測高分即算有證據」：它只看技能有沒有載入，不看載入後做得對不對。
- 受測模型寫「未記錄」。否決用現在的 `/model` 回填（不一定是受測模型），也否決為補這欄重跑。
- 不寫 ADR：以上都能從 git 還原。

## Open questions

無。
