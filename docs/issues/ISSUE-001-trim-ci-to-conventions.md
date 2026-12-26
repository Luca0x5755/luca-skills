# CI 只保留符合業界慣例的檢查

## Why
CI 需要做減法。逐項比對業界慣例後，有些檢查找不到同樣做法的先例，或只驗文件字句與程式寫法。這些檢查有維護成本，卻不證明行為正確。另外，測試失敗時 CI 記錄看不到原因，每次都得在本機重跑。

## Scope
- `scripts/check.sh` 的檢查項目
- ops-script 兩支骨架測試的斷言
- Windows workflow 的 job 拆法
- 測試失敗時的回報
- 引用上述檢查的文件：`CLAUDE.md`、`hooks/HOOKS.md`、`writing-hooks` 技能與能力文件

## Promises

新增：

PR-CHECK-06 — `check.sh` 只有 11 個編號區塊：[1]、[2]、[4]、[5]、[21]、[29]、[30]、[33]、[35]–[37]；編號不重排。
PR-CHECK-07 — [1]、[2]、[4]、[5]、[21]、[36] 各自檢查的規則被違反時，報紅並點名；[1] 含缺 `description`。
PR-CHECK-08 — [29] 只檢查 `scripts/`、`hooks/` 頂層沒有 `test-*`。
PR-CHECK-09 — [35] 在 `git-commit/SKILL.md` 出現 `git push`，或缺少 `git commit -F`、`git switch -c` 時報紅；不檢查 `disable-model-invocation`。
PR-CHECK-10 — `tests/test-tooling.sh` 的任一支測試失敗時，印出該測試的輸出；通過的測試不印。
PR-CHECK-11 — CI 裡 `check.sh` 報紅時，`tests/test-tooling.sh` 照樣執行，該 job 仍以失敗結束。
PR-CHECK-12 — 一個 PR 最多四條 check：`invariants`、`issues-check`，以及 PowerShell 5.1 與 7 各一條。後兩條各自跑完 `test-manage.ps1` 與 `test-ops-script-skeleton.ps1`；前一支失敗，後一支照樣跑，job 仍以失敗結束。
PR-OPS-104 — 骨架測試不斷言三類內容：技能文件的字句、骨架原始碼的字串、版面與顏色。例外是 BOM、語法檢查、ops-lib 逐字相同，以及每個子命令的標籤集合。
PR-OPS-105 — 骨架的結束碼、副作用、回傳值與訊息片段，凡現有斷言都保留，bash 由 `tests/test-tooling.sh` 接上，PowerShell 由 Windows CI 跑。只靠 PR-OPS-104 所列內容驗證的承諾改靠 review，並列在能力文件的〈驗證〉。
PR-OPS-106 — ops-script 的 `SKILL.md` 不超過 150 行；兩種語言共用的規則只在 `SKILL.md` 寫一次，`POWERSHELL.md` 只寫 PowerShell 不同之處與函式對照表。靠 review，沒有位元組上限。

退役：

PR-CHECK-01 — retired：由 PR-CHECK-06 取代
PR-CHECK-02 — retired：由 PR-CHECK-07 取代
PR-CHECK-03 — retired：由 PR-CHECK-08 取代
PR-CHECK-05 — retired：由 PR-CHECK-09 取代
PR-OPS-17 — retired：由 PR-OPS-104、PR-OPS-105 取代
PR-OPS-45 — retired：由 PR-OPS-104、PR-OPS-105 取代
PR-OPS-52 — retired：由 PR-OPS-104、PR-OPS-105 取代
PR-OPS-103 — retired：由 PR-OPS-106 取代

## Out of scope
- **Windows 的路徑過濾**：拿掉會讓更多 PR 跑 Windows，與減法相反。
- **main 的分支保護**：那是新增 GitHub 設定。
- **精簡 `ops-script` 的行為承諾**：本次只改怎麼驗證，不改骨架行為。
- **換成現成工具**：不引入 markdownlint、Vale 之類的依賴。

## Decisions
- **整條刪 [3]、[10]、[14]、[40]**。否決：縮小範圍後保留。
- **[35] 只刪觸發旗標那半**。否決整條刪：`guard-git` 只擋強制推送，刪掉後沒有檢查會擋 `git-commit` 寫進 `git push`。
- **刪版面與顏色斷言，保留訊息片段**。否決全刪：訊息片段常是行為的唯一證據。標籤集合依 [ADR-0006](../adr/0006-ops-script-tags-are-free-display-text-and-subcommands-call-confirmation-and-elevation-themselves.md) 保留。
- **Windows 只按版本拆 job**。否決再按測試檔拆：等待時間較短（估計約 2 分鐘對 3 分鐘），但多兩條 check，查過的 PowerShell 專案也沒有先例。
- **刪檢查、留規則**：draft 列進 README、hook 三方對齊、約 150 行就拆檔，都改靠 review。例外是 12000 與 7000 位元組上限，查無出處，連規則一起刪。

## Open questions
無。
