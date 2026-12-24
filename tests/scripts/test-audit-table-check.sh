#!/usr/bin/env bash
# audit-truth 的 check-table.py 回歸規格：假 repo＋假比對表，看 exit code、點名的列與排序結果。
# 行為變更必須先改這份規格 — 沒有檢查的規則不是規則，是願望。
# 執行：bash tests/scripts/test-audit-table-check.sh（tests/test-tooling.sh 會跑）
set -u
cd "$(dirname "$0")/../.."
CHECK="$PWD/skills/draft/audit-truth/check-table.py"

fail=0
tmp=$(mktemp -d)
trap 'cd / && rm -rf "$tmp"' EXIT
cd "$tmp" || exit 9
mkdir -p repo/src repo/docs
printf 'export const LIMIT = 3;\nfunction retry(a, b) {\n  return a || b;\n}\n' > repo/src/a.ts
printf 'const s = `${n} 人`;\nuse("x");\n' > repo/src/b.ts
printf '# 規格\n\n重試上限是 **3 次**，超過就\n停止。\n' > repo/docs/spec.md

HEAD_ROW='| document#heading | claim, verbatim | counterpart path + anchor + verbatim quote | result |
| --- | --- | --- | --- |'
t() {  # t <名稱> <預期 exit> <輸出須含，可空> <資料列…>
  name=$1; want=$2; need=$3; shift 3
  { printf '%s\n' "$HEAD_ROW"; printf '%s\n' "$@"; } > table.md
  out=$(python3 "$CHECK" table.md --repo repo 2>&1); got=$?
  if [ $got -ne "$want" ]; then echo "✗ $name：exit $got，預期 $want"; echo "$out" | sed 's/^/    /'; fail=1
  elif [ -n "$need" ] && ! printf '%s' "$out" | grep -qF -- "$need"; then echo "✗ $name：輸出沒有「$need」"; echo "$out" | sed 's/^/    /'; fail=1
  else echo "✓ $name"; fi
}

OK='| docs/x.md#A | 上限 3 | src/a.ts LIMIT — `export const LIMIT = 3;` | Holds |'
t '合格的表' 0 '' "$OK"
t '列出每份文件的筆數' 0 'docs/x.md Holds 1' "$OK"
t '五欄報錯並點名行號' 1 'line 4: 5 cells' "$OK" '| 1 | docs/x.md#A | 上限 | src/a.ts `LIMIT = 3` | Holds |'
t '不認得的結果報錯' 1 'result' '| docs/x.md#A | 上限 | src/a.ts `LIMIT = 3` | OK |'
t '沒有引文報錯' 1 'no quote' '| docs/x.md#A | 上限 | src/a.ts LIMIT | Holds |'
t '引文不存在報錯' 1 'LIMIT = 9' '| docs/x.md#A | 上限 | src/a.ts `LIMIT = 9` | Divergent |'
t 'Unchecked 不需要引文' 0 '' '| docs/x.md#A | 標題 | — | Unchecked: no checkable claim |'
t 'ABSENT 不核對搜尋詞' 0 '' '| docs/x.md#A | 有 foo | ABSENT — 在 src/ 搜尋 `fooBar` | Divergent |'
t '引文裡的跳脫直線不算欄位' 0 '' '| docs/x.md#A | 或 | src/a.ts retry — `return a \|\| b;` | Holds |'
t '刪節號兩側各自核對' 0 '' '| docs/x.md#A | 重試 | src/a.ts — `function retry…return a` | Holds |'
t '跨行與粗體的文件引文' 0 '' '| docs/x.md#A | 上限 | docs/spec.md §規格 「重試上限是 3 次，超過就停止」 | Equal |'
t '引文裡的反引號可用別的符號代替' 0 '' '| docs/x.md#A | 人數 | src/b.ts s — `const s = ˋ${n} 人ˋ;` | Holds |' "| docs/x.md#B | 人數 | src/b.ts s — \`const s = '\${n} 人';\` | Holds |"
t '雙反引號包住的引文' 0 '' '| docs/x.md#A | 人數 | src/b.ts s — ``const s = `${n} 人`;``；src/a.ts LIMIT — `LIMIT = 3` | Holds |'
t '換行寫成符號的引文' 0 '' '| docs/x.md#A | 重試 | src/a.ts — `function retry(a, b) {⏎  return a`；`function retry(a, b) {\n  return a` | Holds |'
t '結果後面可以接說明' 0 '' '| docs/x.md#A | 上限 | src/a.ts `LIMIT = 3` | **Divergent**（low confidence） |'
t 'already filed 是合法結果' 0 '' '| docs/x.md#A | 上限 | src/a.ts `LIMIT = 3` | already filed #7 |'
t '空表報錯' 1 'no rows'
t '第二張表報錯' 1 'second table' "$OK" '' '| a | b | c | d |' '| --- | --- | --- | --- |' "$OK"

# 排序：改寫原檔、依對照來源排列，列數不變
{ printf '%s\n' "$HEAD_ROW" '| d#1 | 甲 | src/z.ts `LIMIT = 3` | Holds |' '| d#2 | 乙 | src/a.ts `LIMIT = 3` | Holds |'; echo; echo '尾註保留'; } > table.md
python3 "$CHECK" table.md --repo repo --sort >/dev/null 2>&1
if [ "$(sed -n 3p table.md | cut -c1-6)" = '| d#2 ' ] && [ "$(sed -n 4p table.md | cut -c1-6)" = '| d#1 ' ] && grep -qF 尾註保留 table.md; then echo '✓ --sort 依對照來源排序'; else echo '✗ --sort 依對照來源排序'; cat table.md; fail=1; fi
python3 "$CHECK" missing.md --repo repo >/dev/null 2>&1; [ $? -eq 2 ] && echo '✓ 檔案不存在 exit 2' || { echo '✗ 檔案不存在 exit 2'; fail=1; }
exit $fail
