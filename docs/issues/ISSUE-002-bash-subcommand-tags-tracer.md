# 讓 bash 骨架的 `clean [刪資料]` 端到端可用

## Done when

- `skeleton.sh` 的選單列出 `hello`（無標籤）與 `clean`（`[刪資料]`），標籤位在名稱之後、描述之前，兩列描述起始欄位相同（PR-OPS-21、23）。
- 多個標籤時依詞彙表順序印出，後果在前（PR-OPS-22）；`--help` 的子命令列與選單的標籤文字一字不差（PR-OPS-24）。
- 子命令表寫了詞彙表外的詞，畫選單或執行該子命令都結束碼 1，訊息點名那個詞與子命令名（PR-OPS-46）。
- ops-lib 有 `confirm_tags "<提示>"`：帶 `-y` 不問就過；沒 `-y` 又沒終端機時結束碼 2 並點名 `-y`；終端機上提示以「這會刪資料。」開頭再接作者的提示，預設 No（PR-OPS-26～28）。
- 掛後果標籤的子命令沒通過 `confirm_tags` 就呼叫 `run` 時，指令不執行、結束碼 1、訊息點名子命令名與 `confirm_tags`；`--dry-run` 不受此限；沒掛後果標籤的子命令 `run` 照舊（PR-OPS-29～31）。`confirm` 行為不變（PR-OPS-32）。
- `clean` 先列出 `hello` 建的目錄，再 `confirm_tags`，再經 `run` 刪除；`--dry-run` 只印（PR-OPS-37）。
- `tests/scripts/test-ops-script-skeleton.sh` 鎖住 `hello` 無標籤、`clean` 為刪資料，並為上列 promise 各有斷言（PR-OPS-38）；`[需確認]` 相關斷言改寫。
- ops-lib 區段標 v9，逐字複製進 `scripts/manage.sh`；`tests/scripts/test-manage.sh` 與 `bash scripts/check.sh` 綠。

## Context

規格：`docs/issues/ISSUE-001-ops-script-subcommand-tags.md`；設計理由：`docs/adr/0004-ops-script-subcommands-carry-closed-vocabulary-tags-that-drive-confirmation.md`。這張是曳光彈：只做 bash，提權檢查留給下一張。

## Blocked by

Blocked by: none

## Notes

- `run`、`run_command`、選單（`menu_items`、`confirm_pad`、`CONFIRM_MARK`）都在 ops-lib 區段**外**（`skeleton.sh` 的 `END ops-lib` 之後），屬每支腳本自己的部分；只有 `confirm_tags` 進 ops-lib。`confirm_tags` 需要的「目前子命令的後果標籤」由區段外的 `run_command` 設成變數傳過去，`run` 檢查 `confirm_tags` 留下的旗標。
- 詞彙對照表（十個詞 → 後果／前提）放在骨架裡；提權檢查（下一張）也會讀它。
- `table_desc` 會吃掉名稱後的所有空白，所以補空白仍由選單負責，`#/` 列要手動對齊，讓 `--help` 也對齊。
- 骨架現在沒有 `-y`，`clean` 要自己解析 `-y`。
- `manage.sh` 這張只同步 ops-lib 區段；它的子命令表、`[需確認]` 與 `uninstall` 的確認留給 ISSUE-006，否則 `test-manage.sh` 的逐字比對在分支中途會紅。
- bash 測試在 Linux 跑（Windows 上用 WSL）。
