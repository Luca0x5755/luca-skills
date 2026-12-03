# Hook 地圖

本 repo 掛載的每一條 hook：它掛在哪個事件、擋什麼、為什麼。技能裡的禁令是模型自律，hook 是機器強制 — 兩者同構，後者不會忘。

三方對齊由 `scripts/check.sh` 強制：`.claude/settings.json` 的掛載 ↔ `hooks/` 目錄的腳本 ↔ 本檔的 `## <腳本名>` 條目，缺一即紅。每支腳本另在 `tests/hooks/` 有同名 `test-*.sh` 測試，由 `tests/test-tooling.sh` [8] 在 CI 跑；改了 hook 就手動跑一次。

## guard-git.sh

- **事件**：PreToolUse（matcher: Bash）。
- **擋**：`git add -A`／`git add .`、force push、`git reset --hard`（唯一放行 `git reset --hard HEAD`：只丟未提交變更、不動分支指標，/refactor 撤退用）、`--no-verify`（含別名 `git commit -n`）、`gh pr merge`（連同 `gh api …/merge` 這條後門）；以及 `git commit` 的三條形狀規則 — 在 main／master 上一般 commit（同一指令裡先 `git switch -c`／`checkout -b` 的放行）、`-m`／`--message`／`--trailer` 內嵌訊息（要 `-F` 檔案）、`-F` 檔案含 `Co-Authored-By`／`Claude-Session`／`Generated with` trailer；`gh pr create`／`gh pr edit` 的 `--body-file`／`-F` 檔案含同一組 trailer。`git -C <path>`／`git -c k=v` 夾在 `commit` 前也照樣套用 commit 規則。
- **已知限制**：`-C` 之下的分支檢查與相對路徑的訊息檔，仍以 hook 的 cwd 解析，不是 `-C` 指向的 repo；`-F -` 讀不到檔，放行。這三條沒有實證造成問題，未加 hook。
- **發布例外**：main／master 可用單獨的 `git commit -F <file>` 或 `--file=<file>` 提交版本更新。標題須為 `Bump version to <version>`，index 非空且只含既有 package.json、.claude-plugin/plugin.json、pyproject.toml、Cargo.toml 或 *.csproj 的版本行替換，所有新版本須與標題一致；混入其他變更、amend、`-a`、路徑參數與 trailer 仍擋。使用者預覽核准由 git-release 流程負責，hook 驗證提交形狀；其他版本格式須先擴充護欄與測試。
- **為什麼**：staging 只收逐一點名的檔案，一把抓會掃進沒人選的改動；合併是使用者的按鈕；歷史改寫與跳過檢查不是代理的權限。三條 commit 形狀規則由機器強制：技能會跳過讀取直接 commit，散文被跳過，再加散文沒用。exit 2，stderr 告訴模型正確做法。
- **關係**：`setup-skills` 會把本腳本逐位元組複製進目標 repo 的 `.claude/hooks/`。

## guard-secrets.sh

- **事件**：PreToolUse（matcher: Bash）。
- **擋**：`git commit` 時掃 staged diff 的新增行，抓憑證字面值（`TEST_PW = "…"`、`"password": "…"`）。讀環境變數、樣板佔位、散文提及，以及整個值就是命令替換或參數展開的（`"$(get_env X)"`、`"$VAR"`）都放行。exit 2。
- **為什麼**：這是 `/browser-evidence` 「憑證一律讀環境或庫外檔」那條散文的機器版 — 散文擋不住，密碼進了公開分支，而 force-push 不等於刪除。
- **定位**：優先使用 payload.cwd 所屬 Git root 的整份 index；路徑無法進入時擋下提交，避免掃錯樹。
- **關係**：與 guard-git.sh 同為 `setup-skills` 外發的護欄組。

## guard-private-terms.sh

- **事件**：PreToolUse（matcher: Bash）。
- **擋**：含 `git commit` 或 `gh pr|issue create|edit|comment` 的指令，其指令文字（涵蓋 `-m`、`--title`、`--body`、heredoc）或 `-F`／`--file`／`--body-file` 檔案含私有名單上的詞（不分大小寫）。名單在 repo 外，預設 `~/.claude/private-terms.txt`（`PRIVATE_TERMS_FILE` 可覆寫），一行一詞、`#` 為註解；沒有名單就放行。exit 2。
- **為什麼**：CLAUDE.md〈repo 內容的邊界〉的機器版 — 名單本身就是不該進 repo 的資訊，所以只能放在 repo 外；代理寫 commit 與 PR 時最常把對話案例與其他專案名帶進來。
- **已知限制**：沒列進名單的泛稱擋不到；同一指令裡別處提到名單詞（例如前面的 `grep`）也會連帶擋下。
- **關係**：只在本 repo 掛載，不外發 — 複製進其他專案會讓那個專案連自己的名字都寫不進去。檔案面的同一份名單由 `check.sh` [19] 掃。

## guard-penpot.sh

- **事件**：PreToolUse（matcher: `mcp__penpot__execute_code|mcp__penpot__export_shape`）。
- **擋**：`execute_code` 的程式碼出現 `penpotUtils.findShape(`／`findShapes(`／`findShapeById(` — 不論帶不帶 root，含 `?.` 與斷行的鏈式寫法；`export_shape` 的 `shapeId` 不是 `selection`／`page`。stderr 給替代寫法：`currentPage.getShapeById`、`currentPage.findShapes({…})`（必要時 `.filter(pred)`）、先設 `penpot.selection` 再 `export_shape({shapeId: "selection"})`。缺 `jq` 時放行。
- **為什麼**：這是效能規則，照 `/writing-hooks` 的分層本該留在 prose — 破例。Penpot MCP 官方 instructions 教的正是不帶 root 的 `penpotUtils` 搜尋，它走遍每一頁、為每個物件建 proxy：16 頁 32,173 物件實測 23 秒，`getShapeById` 1 ms；`export_shape` 帶 UUID 時工具內部寫死同一個搜尋。我們的 prose 對上更權威的 prose 守不住，判斷又是確定性的。不數參數：用 regex 數括號裡的逗號必然誤判，而替代寫法實測反而較快。上游修好 `findShapeById` 時，此 hook 可拆。
- **已知限制**：別名（`const u = penpotUtils; u.findShapes(…)`）擋不到 — 防的是被誤導的模型，不是對手。
- **關係**：`setup-skills` 在專案使用 Penpot 時，把本腳本逐位元組複製進目標 repo 的 `.claude/hooks/`；`frontend-spec` 的前置條件要求它存在。

## check-on-stop.sh

- **事件**：Stop。
- **擋**：不變量表面（`skills/`、`.claude-plugin/`、`README.md`、`package.json`）有未提交變更且 `check.sh` 紅著，不准收工。hook 只在該表面有未提交變更時才觸發，觸發後跑整份 `check.sh`；hook 與安裝器測試在 `test-tooling.sh`，不在此跑。查 `stop_hook_active` 防無限迴圈。
- **為什麼**：紅著收工的 session 把爛攤子留給下一個 session。
- **定位**：有 payload.cwd 時定位到該工作樹 root（含子目錄）；沒有時保留 hook 位置的相容定位。
- **關係**：只在本 repo 掛載，不外發。

## 原則

確定性檢查優先、訊息帶「擋了什麼＋為什麼＋正確做法」、少而必然 — 每加一條 hook 就加一份延遲與誤擋風險。判準與寫法見 `/writing-hooks`。
