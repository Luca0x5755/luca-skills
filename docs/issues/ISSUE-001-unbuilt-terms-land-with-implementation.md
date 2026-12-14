# 還沒成立的術語跟著實作落地，grill-with-docs 一次收尾

## Why

`/grill-with-docs` 規定訪談一結束就把新詞寫進 `GLOSSARY.md`，可是 GLOSSARY 是現行文件，只能寫程式此刻已經成立的事。訪談定下的詞如果描述的是還沒實作的東西，代理只有兩條路：照字面寫進去，讓下游代理誤以為功能已經存在；或者不寫，讓詞和沒過 ADR 門檻的決定只留在對話裡，對話一結束就消失。另外，訪談結束後使用者要先回一次「確認」，再輸入下一步，同樣的意思要表達兩次。

## Scope

- `skills/core/grill-with-docs/SKILL.md`：分清「已成立」與「未成立」的詞，改寫下一步的判斷，收尾改成一次完成。
- `skills/core/to-spec/SKILL.md`：規格格式新增 `## Terms`。
- `skills/core/implement/SKILL.md`、`skills/core/implement-spec/SKILL.md`、`skills/core/run-queue/SKILL.md`：詞條寫入 GLOSSARY，並在刪除規格前檢查。
- `scripts/check.sh` 新開一個編號區塊，`CLAUDE.md` 補上對它的引用。
- `docs/capabilities/current-docs.md` 收錄下列承諾。

## Promises

PR-DOCS-15 — `/grill-with-docs` 在訪談結束時，只把「現在的程式已經讓定義成立」的詞寫進 `GLOSSARY.md`。定義要等實作才成立的詞，包括新詞，以及已經存在但要改意思的詞，都不寫進 GLOSSARY，改由規格的 `## Terms` 承接。
PR-DOCS-16 — `/grill-with-docs` 結束時，如果還有未成立的詞，或沒過 ADR 門檻的決定，下一步一律報 `/to-spec`，不報 `/implement`。
PR-DOCS-17 — `/to-spec` 的規格格式有一個可省略的 `## Terms` 小節，每條寫成 GLOSSARY 詞條的格式（詞、定義、`_Avoid_`）。沒有未成立的詞時省略。
PR-DOCS-18 — `/implement` 把規格 `## Terms` 中「這張票讓它成立」的詞條寫進 `GLOSSARY.md`，和程式放在同一個 commit。
PR-DOCS-19 — `/implement`、`/implement-spec`、`/run-queue` 刪除規格前，先檢查它 `## Terms` 的每一條都已經在 `GLOSSARY.md`。缺任何一條就保留規格，並回報未完成。
PR-DOCS-20 — `/grill-with-docs` 在訪談結束時一次做完三件事：總結、寫入已成立的內容並 commit、報下一步。不另外等使用者確認。總結最後註明「直接執行下一步就等於確認，有異議直接回覆」。這是只在 `/grill-with-docs` 內生效的覆寫，`/grilling` 的「確認前不動手」不變。
PR-DOCS-21 — `check.sh` 新開一個編號區塊，用 grep 檢查 PR-DOCS-15～20 的標記句在對應技能裡；`CLAUDE.md` 的 check 編號清單引用這個區塊。

## Out of scope

- `/grilling` 本身不改。它會被單獨使用，也會被其他技能包在裡面用，那些情境需要「確認前不動手」來保護。
- 混進詞條的畫面行為描述，不另外加規則。`domain-modeling` 已經禁止實作細節進 GLOSSARY。
- 遠端規格不加刪除前的檢查。遠端規格不會被刪除，靠 PR-DOCS-18 逐票寫入就夠了。
- 這次的決定都不寫 ADR。它們都是技能文字，改回來只要一個 PR，不符合「很難回頭」。

## Decisions

- **GLOSSARY 是現行文件**，未成立的詞跟著實作落地，和 ADR 用同一條規則。被否決的方案：把 GLOSSARY 當成「語言」，定案就先寫。這會讓 `/implement` 拿一個程式裡找不到的詞來命名，或以為功能已經存在。
- **判斷標準是「現在的程式是否已讓定義成立」**。已經存在的詞要改意思，也算未成立。被否決的方案：只看詞是不是新的。這樣改意思的詞會讓 GLOSSARY 和程式對不上。
- **未成立的詞和沒過門檻的決定共用同一個暫存處：規格**（決定放 `## Decisions`，詞放 `## Terms`）。被否決的方案：由 `/grill-with-docs` 自己開票，會和 `/to-tickets` 重疊；或者留在對話裡，正是這次失效的原因。
- **詞在規格裡獨立成 `## Terms` 小節，寫成詞條格式**。被否決的方案：放進 `## Decisions`，搬的時候要先挑出來再改寫格式。
- **術語的寫入與刪除前檢查沿用承諾的機制**。被否決的方案：另外設一個搬運步驟。現成機制已經在刪除規格前把持久內容搬進真相層。
- **確認的工夫只改 `/grill-with-docs`，執行下一步就等於確認**。被否決的方案：改 `/grilling` 本身。本機 commit 可以撤回，所以先寫再讓使用者用回覆修正，代價很低。
- **用 `check.sh` 守住標記句**。被否決的方案：只靠文字約束。本 repo 規定「沒有檢查的規則不是規則」。

## Open questions
