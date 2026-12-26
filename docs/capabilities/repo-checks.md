# 不變量檢查

`scripts/check.sh` 檢查本 repo 能由機器判定的靜態規則：技能清單對得上、範本複本等於正本、文件大小、測試位置、hook 掛載，以及模型觸發提交的指令字串。一次跑完列出所有違規，有任何一條就以結束碼 1 結束；沒有對應檢查的規則靠 review。
服務對象是維護這套技能的人與代理：CI 每次 PR 跑，`hooks/check-on-stop.sh` 在代理收工前跑。

## Promises

PR-CHECK-01 — `check.sh` 只有這 15 個編號區塊：[1]–[5]、[10]、[14]、[21]、[29]、[30]、[33]、[35]–[37]、[40]；編號不重排。
PR-CHECK-02 — [1]–[5]、[10]、[21]、[36]、[40] 各自檢查的規則被違反時，報紅並點名；[1] 含缺 `description`。
PR-CHECK-03 — [14] 只檢查 `setup-skills/SKILL.md` 不超過 150 行；[29] 只檢查 `scripts/`、`hooks/` 頂層沒有 `test-*`。
PR-CHECK-04 — [33] 在 `git-merge/SKILL.md` 出現 `git push`，或缺少 `git merge --abort`、`git commit -F` 時報紅。
PR-CHECK-05 — [35] 在 `git-commit/SKILL.md` 出現 `git push`、帶 `disable-model-invocation`，或缺少 `git commit -F`、`git switch -c` 時報紅。

## 驗證

- `check.sh` 的判定沒有常駐測試；改它時在暫存副本裡逐條改壞，確認報紅並點名。
