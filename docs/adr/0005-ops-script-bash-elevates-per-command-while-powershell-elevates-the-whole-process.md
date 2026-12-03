# 0005：運維腳本的 bash 版逐行提權，PowerShell 版維持整個行程為管理員

Status: Accepted

## 脈絡

掛提權的子命令需要 root 或管理員權限。一個子命令常同時有要 root 的動作（寫 `/etc`、重啟服務）與不要 root 的動作（寫 repo、寫使用者家目錄）。以 `sudo` 執行時，後者建立或改寫的檔案歸 root 所有，使用者之後無法編輯、git 無法寫入；Ubuntu 的 `sudo` 另把 `HOME` 重設為 `/root`，`~` 悄悄指錯地方。兩種錯都不報錯，事後才炸。

Windows 沒有這類問題：UAC 提權不換使用者，`%USERPROFILE%` 與 HKCU 不變，寫進使用者資料夾的檔案繼承父資料夾 ACL；且 Windows 無法在同一行程內逐行提權。兩平台的問題本身不對稱。

## 決定

- **bash**：腳本以一般使用者執行，只有需要 root 的指令包 `as_root`（已是 root 時不加前綴）。
  - 掛提權的子命令，分派器在進子命令前取得憑證：有終端機跑 `sudo -v`，密碼提示出現在任何動作之前；沒有終端機跑非互動的憑證檢查，失敗時的結束碼與修法見 `docs/capabilities/ops-script.md` 的 PR-OPS-60～62，也可改在終端機執行。`--dry-run` 不豁免。
  - EUID 為 0 且有 `SUDO_USER`（以 `sudo` 跑整支）：任何子命令都拒絕（不分有沒有掛提權），結束碼與提示見 `docs/capabilities/ops-script.md` 的 PR-OPS-60～62 — 沒掛提權的子命令寫出的檔案一樣會變成 root 所有。
  - EUID 為 0 且無 `SUDO_USER`（root 的排程、容器、CI）：照常執行。
- **PowerShell**：`Assert-OpsAdmin` 在進子命令前檢查整個行程為管理員，不觸發 UAC、不重新啟動。`POWERSHELL.md` 寫明此處刻意與 bash 不同與理由；「標準使用者在 UAC 輸入另一個管理員帳號」會換身分，列為已知限制。
- **提權**一詞不變，定義改為「子命令有動作需要 root 或管理員權限，操作者必須能提權」；怎麼取得是平台機制。
- ops-lib 升 v11，不留相容層：分派器的函式在逐字區段外，同步既有腳本時一併複製，並在同一變更把掛提權子命令裡要 root 的指令包上 `as_root`。

## 否決的做法

- **分派器檢查 root，不符就要操作者以 `sudo` 重跑**：整個子命令以 root 執行，使用者側動作寫出的檔案歸 root 所有、`HOME` 指向 `/root`，兩者都不報錯；只為求兩平台對稱，解的卻是不對稱的問題。
- **整支以 `sudo` 執行，使用者側動作以 `SUDO_UID` 降權或事後 `chown`**：0004 不用動，但正確性押在作者每一處都記得降權；漏一處就悄悄產生 root 檔，`HOME` 問題也要另外處理。
- **不改 ops-lib，規定混合的子命令一律拆成兩個**：操作者一個流程要跑兩條指令；任何想一次串起兩者的上層子命令又回到逐行提權。
- **第一個 `as_root` 才取得憑證**：使用者側步驟做完才跳密碼提示，取消或無人值守失敗時系統停在半途。
- **分派器預掃參數、`--dry-run` 不取得憑證**：子命令的參數解析漏進分派器，多一個特例。
- **PowerShell 也逐行提權**（`Start-Process -Verb RunAs`）：解的是 Windows 上不存在的問題；開新視窗、跳 UAC，無人值守做不到。

## 代價

- bash 與 PowerShell 的提權行為不再對稱，讀規則的人要知道兩者為什麼不同。
- bash 腳本的作者要逐行判斷誰需要 root；漏包 `as_root` 會在執行時 `Permission denied`。
- 舊的 `sudo <script> …` 排程在同步到 v11 後結束碼 2，要改成該使用者的 crontab 加 NOPASSWD。
- 以真正 root 執行時，寫進 repo 的檔案仍歸 root。
