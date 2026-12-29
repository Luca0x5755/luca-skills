# 移除 CLAUDE.md 的人設

Blocked by: none

## Why

`CLAUDE.md` 開頭的人設自帶決策與 Code Review 兩套輸出格式，和 `/code-review` 等技能自己的格式矛盾，代理會任選一套；已有一次審查因此改用人設格式，沒有走 `/code-review`。

## Scope

- `CLAUDE.md` 從檔頭到 `# 維護規則` 之前，整段換成：

  ```markdown
  # 溝通與心法

  - 用**繁體中文**回覆。
  - 直接、零廢話；對就對、錯就錯，講清楚為什麼。
  - 動手前先問：是真問題嗎？有更簡單的做法嗎？會破壞現有功能嗎？
  ```

- `# 維護規則` 起到檔尾，一字不動。
- repo 根目錄的 `精簡 CLAUDE 檔與 persona 證據.md` 移進 `.scratch/`，不提交、不刪除。
- `bash scripts/check.sh` 全綠。

## Promises

無。`CLAUDE.md` 的文字本身就是正本，在 capability 檔再寫一份承諾只是重述。驗收直接對照 Scope。

## Out of scope

- 改寫、壓縮或標號不變量 1–6：省不到多少 token，卻要重新確認規則意思沒變。
- commit 前強制跑 `check.sh` 的 hook：漏掉時 CI 會擋，hook 卻會拖慢每次 commit。違規反覆漏到 CI 才重新考慮。
- 為 3 層縮排規則另找地方放：它隨人設消失，之後沒有檢查會抓。
- output style、使用者層級的 `CLAUDE.md`：等想在所有專案用同一語氣時再做。

## Decisions

- 刪人設的理由是消除格式矛盾，不是省 token 或提高成功率；後兩者沒有證據。
- 直接刪，不先跑 A/B。否決先測：小型 A/B 證明不了成功率，而且改動一次 revert 就能退回。
- 語氣在 `CLAUDE.md` 留一行。否決 output style：自訂 style 預設會拿掉內建的軟體工程指令，也不會套用到非 fork 的子代理。
- 保留動手前三問，拿掉人名。否決整段刪除：它是人設裡唯一的程序，也接住向後相容與避免過度設計的意思，成本只有一行；效果未經證實。
- 不加「輸出格式以技能為準」。否決理由：兩套格式刪掉後已無衝突可防。
- 以上都能輕易退回，不寫 ADR；理由寫進 PR 的〈設計決定〉。

## Open questions

無。
