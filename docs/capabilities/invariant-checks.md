# 不變量檢查

`scripts/check.sh` 檢查本 repo 的靜態不變量，違反即報紅；其中 [4]、[6]、[9]、[42] 的行為由植入錯誤的副本驗證。
服務對象是維護這套技能的人。

## Promises

PR-REVIEW-12 — `plugin.json` 的 `skills` 列入非 core 技能時，`check.sh` [4] 報紅。
PR-REVIEW-13 — 技能名稱只以另一個較長名稱的前綴出現時（如只有 `/implement-spec`、沒有 `/implement`），`check.sh` [6] 與 [9] 報紅。
PR-REVIEW-14 — `tests/test-tooling.sh` 有測試在副本裡植入 PR-REVIEW-12、13 的錯誤，並斷言 `check.sh` 報紅。

## 驗證

- `bash tests/scripts/test-check.sh`（`tests/test-tooling.sh` [43]）：PR-REVIEW-12～14。
