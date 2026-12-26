# 不變量檢查

`scripts/check.sh` 檢查本 repo 能由機器判定的靜態規則：技能清單對得上、版本相等、錨點有效、範本複本等於正本、測試位置，以及提交類技能的指令字串。一次跑完列出所有違規，有任何一條就以結束碼 1 結束；沒有對應檢查的規則靠 review。
服務對象是維護這套技能的人與代理：CI 每次 PR 跑，`hooks/check-on-stop.sh` 在代理收工前跑。CI 另跑行為測試；測試失敗時，記錄裡看得到那支測試的輸出。

## Promises

PR-CHECK-01 — retired：由 PR-CHECK-06 取代
PR-CHECK-02 — retired：由 PR-CHECK-07 取代
PR-CHECK-03 — retired：由 PR-CHECK-08 取代
PR-CHECK-04 — [33] 在 `git-merge/SKILL.md` 出現 `git push`，或缺少 `git merge --abort`、`git commit -F` 時報紅。
PR-CHECK-05 — retired：由 PR-CHECK-09 取代
PR-CHECK-06 — `check.sh` 只有 11 個編號區塊：[1]、[2]、[4]、[5]、[21]、[29]、[30]、[33]、[35]–[37]；編號不重排。
PR-CHECK-07 — [1]、[2]、[4]、[5]、[21]、[36] 各自檢查的規則被違反時，報紅並點名；[1] 含缺 `description`。
PR-CHECK-08 — [29] 只檢查 `scripts/`、`hooks/` 頂層沒有 `test-*`。
PR-CHECK-09 — [35] 在 `git-commit/SKILL.md` 出現 `git push`，或缺少 `git commit -F`、`git switch -c` 時報紅；不檢查 `disable-model-invocation`。
PR-CHECK-10 — `tests/test-tooling.sh` 的任一支測試失敗時，印出該測試的輸出；通過的測試不印。
PR-CHECK-11 — CI 裡 `check.sh` 報紅時，`tests/test-tooling.sh` 照樣執行，該 job 仍以失敗結束。
PR-CHECK-12 — 一個 PR 最多四條 check：`invariants`、`issues-check`，以及 PowerShell 5.1 與 7 各一條。後兩條各自跑完 `test-manage.ps1` 與 `test-ops-script-skeleton.ps1`；前一支失敗，後一支照樣跑，job 仍以失敗結束。

## 驗證

- `check.sh` 的判定沒有常駐測試；改它時在暫存副本裡逐條改壞，確認報紅並點名。
- PR-CHECK-10～12 沒有常駐測試：PR-CHECK-10 在暫存副本放一支會失敗的測試確認；PR-CHECK-11、12 看 PR 上的實際執行。
