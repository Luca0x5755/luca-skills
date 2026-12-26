# 精簡 check.sh：只留有依據的檢查

## Why

`scripts/check.sh` 有 31 條檢查。其中一部分找不到公開專案的先例，另一部分是在釘技能裡的句子，改個措辭就會報紅。維護者要的是減法：只留做法有依據的檢查，其餘移除，規則改由 review 把關。

## Scope

- 刪除 16 條檢查：[6]、[7]、[9]、[12]、[13]、[15]–[20]、[22]、[34]、[38]、[41]、[42]。
- 縮小 6 條檢查：[14]、[29]、[30]、[33]、[35]、[37]，縮到 PR-CHECK-03～05、PR-DOCS-31 寫的範圍。
- 刪除 `scripts/check-retired.sh`、`tests/scripts/test-check-retired.sh`、`test-tooling.sh` 的 [39]，以及 `check.yml` 裡呼叫它的步驟和只為它存在的設定。
- `CLAUDE.md`：刪掉「加規則就要加檢查」一句；標明不變量 1–5 有檢查、6 靠 review；移除指向已刪檢查的引用。`check.sh` 檔頭同樣改寫。
- 其他引用一起改：`hooks/HOOKS.md`、`guard-private-terms.sh` 與 `windows.yml` 的註解、`test-tooling.sh` 的檔頭與 [25]、[26] 標題、`docs/capabilities/` 的〈驗證〉。

## Promises

PR-CHECK-01 — `check.sh` 只有這 15 個編號區塊：[1]–[5]、[10]、[14]、[21]、[29]、[30]、[33]、[35]–[37]、[40]；編號不重排。
PR-CHECK-02 — [1]–[5]、[10]、[21]、[36]、[40] 的判定不變：原本會報紅的違規照樣報紅並點名。
PR-CHECK-03 — [14] 只檢查 `setup-skills/SKILL.md` 不超過 150 行；[29] 只檢查 `scripts/`、`hooks/` 頂層沒有 `test-*`。
PR-CHECK-04 — [33] 在 `git-merge/SKILL.md` 出現 `git push`，或缺少 `git merge --abort`、`git commit -F` 時報紅。
PR-CHECK-05 — [35] 在 `git-commit/SKILL.md` 出現 `git push`、帶 `disable-model-invocation`，或缺少 `git commit -F`、`git switch -c` 時報紅。
PR-DOCS-31 — [30]、[37] 只檢查複本等於正本：`docs/agents/domain.md` 帶有分類範本與 capability 檔形狀的全文，`docs/agents/issue-tracker.md` 帶有分流判準範本的全文。

退役的承諾：

PR-DOCS-04 — retired：重述範本不再由機器檢查。
PR-DOCS-14 — retired：由 PR-DOCS-31、PR-CHECK-03 取代。
PR-DOCS-21 — retired：標記句不再由機器檢查。
PR-DOCS-30 — retired：一次性文件的路徑不再由機器檢查。
PR-OPS-55 — retired：`windows.yml` 的內容不再由機器檢查。
PR-RETIRED-04 — retired：刪範本要登記，改由 review 把關。
PR-RETIRED-05 — retired：清單與資料夾的比對，改由 review 把關。

## Out of scope

- 規則本身與技能行為：這次只減檢查。描述技能行為的承諾全部保留，〈驗證〉改寫為沒有機械檢查。
- `retired.md` 清單與 `/setup-skills` 的 Section H：照常使用。
- `check-on-stop.sh`、`guard-private-terms.sh` 的行為：不變。
- `tests/` 裡釘句子的斷言（例如 ops-script 骨架測試）：這次只處理 `check.sh`。其餘測試檔檔頭的「沒有檢查的規則不是規則」也不動，那裡講的是改行為要先改測試。
- 以後新增檢查的門檻：這次的「要有先例」不成為常設規則。

## Decisions

- **方法與對象類型都和先例相同，就算有依據**，所以 [4]、[10]、[21] 保留。否決：只要有差異就刪。漏列的技能不會發佈、沒掛載的 hook 不會執行，兩者都不會有提醒。
- **釘句子的檢查移除，指令字串的檢查保留**。[33]、[35] 守的是「模型可以自己提交，但不能推送」。否決：全刪，會失去這條界線的檢查；全留，改措辭就報紅。
- **檢查刪了，規則留著**，由 review 把關。否決：規則一起刪，會把減檢查變成改規範。
- **編號留空號**。否決：重新編號，`test-tooling.sh` 與各文件的引用會全部跟著變。
- **`PR-CHECK` 是新的承諾區**：`check.sh` 沒有自己的 capability 檔，落地時新增一個承接 PR-CHECK-01～05。
- **接受的風險**：檔案內容與分支名沒有機器擋私有詞；新的 bash 測試沒接上 CI、刪範本沒登記，都不會有提醒。

## Open questions

無。
