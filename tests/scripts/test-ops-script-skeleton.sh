#!/usr/bin/env bash
# ops-script 骨架的回歸規格。兩個接縫：CLI（bash skeleton.sh <args> 的結束碼／輸出／副作用）
# 與 LIB（SKELETON_LIB=1 source 之後呼叫共用段）。不碰內部變數，不測真終端機分支（沒有 pty）。
# 執行：bash tests/scripts/test-ops-script-skeleton.sh（tests/test-tooling.sh 會跑）
set -u
cd "$(dirname "$0")/../.."
SK="$PWD/skills/draft/ops-script/skeleton.sh"

fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

verdict() {  # verdict <ok|ng> <name>
  if [ "$1" = ok ]; then printf '  ✓ %s\n' "$2"; else printf '  ✗ %s\n' "$2"; fail=1; fi
}
expect() {  # expect <name> <want> <got>
  if [ "$2" = "$3" ]; then verdict ok "$1"; else verdict ng "$1（想要「$2」，實得「$3」）"; fi
}
contains() {  # contains <name> <haystack> <needle>
  case "$2" in *"$3"*) verdict ok "$1" ;; *) verdict ng "$1（找不到「$3」）" ;; esac
}
# lib <script>：以 LIB 模式 source 骨架後執行一段 shell；回傳其結束碼
# 片段之後的參數原樣成為片段裡的 $1、$2…，值不必拼進程式碼字串。
lib() {
  local code=$1
  shift
  SKELETON_LIB=1 bash -c 'source "$1"; code=$2; shift 2; eval "$code"' _ "$SK" "$code" "$@"
}
# menu_rows [前置程式碼] [參數...]：跑 run_menu、立刻讀到 EOF，取畫面上的子命令列（「  N) …」，N 從 1 起；0 號說明列不算）
menu_rows() {
  local pre=${1:-:}
  shift $(($# > 0 ? 1 : 0))
  lib "$pre; run_menu" "$@" </dev/null 2>&1 | grep -E '^ +[1-9][0-9]*\) '
}

echo "[CLI] --help 與用法"
out=$(bash "$SK" --help </dev/null 2>"$tmp/err"); rc=$?
expect "--help 回 0" 0 "$rc"
expect "--help 的 stderr 為空" "" "$(cat "$tmp/err")"
want=$(sed -n 's/^#\/ \{0,1\}//p' "$SK")
expect "--help 逐字等於檔頭 #/ 行" "$want" "$out"

echo "[CLI] 用法錯誤一律 2"
out=$(bash "$SK" </dev/null 2>"$tmp/err"); rc=$?
expect "無參數且無終端機回 2" 2 "$rc"
expect "無參數時 stdout 為空" "" "$out"
contains "無參數時 stderr 印用法" "$(cat "$tmp/err")" "用法"
bash "$SK" --bogus >/dev/null 2>&1 </dev/null; expect "--bogus 回 2" 2 $?
bash "$SK" nosuchcmd >/dev/null 2>&1 </dev/null; expect "未知子命令回 2" 2 $?
out=$(bash "$SK" hello --bogus 2>&1 </dev/null); expect "hello --bogus 回 2" 2 $?
contains "hello 的未知參數訊息用「未知」" "$out" "hello 未知的參數：--bogus"

echo "[CLI] hello 與 --dry-run"
d="$tmp/hello-out"
out=$(HELLO_DIR="$d" bash "$SK" hello --pick alpha --dry-run </dev/null 2>&1); rc=$?
expect "hello --dry-run 回 0" 0 "$rc"
contains "--dry-run 印出將執行的指令" "$out" "mkdir -p"
[ ! -e "$d" ] && verdict ok "--dry-run 不做事" || verdict ng "--dry-run 不該建立目錄"
HELLO_DIR="$d" bash "$SK" hello --pick alpha >/dev/null 2>&1 </dev/null; expect "hello 回 0" 0 $?
[ -d "$d" ] && verdict ok "hello 真的建立目錄" || verdict ng "hello 沒建立目錄"

echo "[CLI] 測試接縫 SKELETON_LIB 嚴格比對 \"1\""
out=$(SKELETON_LIB=1 bash "$SK" 2>&1 </dev/null); rc=$?
expect "LIB=1 直接執行回 0" 0 "$rc"
expect "LIB=1 直接執行不跑 main" "" "$out"
for v in "" 0 true 1x; do
  out=$(SKELETON_LIB="$v" bash "$SK" --help 2>&1 </dev/null)
  contains "LIB=「$v」照常跑 main" "$out" "用法"
done

echo "[CLI] 拒絕 source"
out=$(bash -c 'source "$1"; echo "rc=$?"; shopt -qo errexit && echo errexit-on || echo errexit-off' _ "$SK" 2>&1 </dev/null)
contains "source 被擋、回傳非 0" "$out" "rc=1"
contains "source 被擋時有訊息" "$out" "✗"
contains "呼叫端 shell 沒被設 errexit" "$out" "errexit-off"
out=$(SKELETON_LIB=true bash -c 'source "$1"; echo "rc=$?"' _ "$SK" 2>&1 </dev/null)
contains "LIB=true 的 source 仍被擋" "$out" "rc=1"

echo "[CLI] 檔案結構與語法"
b=$(grep -n '^# ---- BEGIN ops-lib v16 ----$' "$SK" | cut -d: -f1)
e=$(grep -n '^# ---- END ops-lib ----$' "$SK" | cut -d: -f1)
[ -n "$b" ] && [ -n "$e" ] && [ "$b" -lt "$e" ] && verdict ok "BEGIN 標記在 END 標記之前" || verdict ng "ops-lib 標記缺漏或順序錯"
for fn in die confirm require_tty select_one pick_one_by_name; do
  l=$(grep -n "^$fn()" "$SK" | cut -d: -f1)
  [ -n "$l" ] && [ -n "$b" ] && [ -n "$e" ] && [ "$l" -gt "$b" ] && [ "$l" -lt "$e" ] \
    && verdict ok "$fn 定義在標記之間" || verdict ng "$fn 沒定義在 ops-lib 標記之間"
done
bash -n "$SK" && verdict ok "bash -n 通過" || verdict ng "bash -n 失敗"
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck "$SK" >/dev/null 2>&1 && verdict ok "shellcheck 零警告" || verdict ng "shellcheck 有警告"
else
  echo "  - shellcheck 未安裝，略過"
fi

echo "[LIB] die"
out=$(lib 'die "標題" "修法一行"' 2>"$tmp/err"); rc=$?
expect "die 結束碼 1" 1 "$rc"
expect "die 的 stdout 為空" "" "$out"
expect "die 兩行格式" "$(printf '✗ 標題\n    修法一行')" "$(cat "$tmp/err")"
lib 'die_with 2 "x" "y"' >/dev/null 2>&1; expect "die_with 2 結束碼 2" 2 $?

echo "[LIB] confirm"
for a in y Y; do
  printf '%s\n' "$a" | lib 'confirm "繼續？"' >/dev/null 2>&1; expect "輸入 $a 回 0" 0 $?
done
for a in n "" maybe; do
  printf '%s\n' "$a" | lib 'confirm "繼續？"' >/dev/null 2>&1; expect "輸入「$a」回 1（預設 No）" 1 $?
done
lib 'confirm "繼續？"' </dev/null >/dev/null 2>&1; expect "EOF 回 1" 1 $?
out=$(echo n | lib 'confirm "繼續？"' 2>&1); contains "提示含 [y/N]" "$out" "[y/N]"

echo "[LIB] require_tty 只看 stdin"
lib 'require_tty' </dev/null >/dev/null 2>&1; expect "stdin 非終端機回 2" 2 $?
echo "[LIB v7] require_tty 收呼叫端的修法；不給就沿用通用句"
out=$(lib 'require_tty "改用 --pick alpha"' </dev/null 2>&1); rc=$?
expect "給修法時仍回 2" 2 "$rc"
contains "給修法時印出那句修法" "$out" "    改用 --pick alpha"
case "$out" in *改用選項或參數*) verdict ng "給了修法不該再印通用句" ;; *) verdict ok "給了修法就不印通用句" ;; esac
out=$(lib 'require_tty' </dev/null 2>&1)
contains "不給修法時印通用句" "$out" "改用選項或參數傳入所需的值，或在終端機中執行"

echo "[LIB] 顏色開關（覆寫 _is_tty 模擬終端機）"
esc=$(printf '\033')
colored() {  # colored <env 前綴...>：模擬終端機，色碼是否出現在 die 的 stderr
  env "$@" bash -c 'SKELETON_LIB=1; source "$1"; _is_tty() { return 0; }; color_init; die x y' _ "$SK" 2>&1 >/dev/null </dev/null
}
contains "條件全成立時有色碼" "$(colored NO_COLOR= TERM=xterm)" "$esc["
case "$(colored NO_COLOR=1 TERM=xterm)" in *"$esc["*) verdict ng "NO_COLOR 非空應關閉色碼" ;; *) verdict ok "NO_COLOR 非空關閉色碼" ;; esac
case "$(colored NO_COLOR= TERM=dumb)" in *"$esc["*) verdict ng "TERM=dumb 應關閉色碼" ;; *) verdict ok "TERM=dumb 關閉色碼" ;; esac
out=$(bash -c 'SKELETON_LIB=1; source "$1"; _is_tty() { return 1; }; color_init; die x y' _ "$SK" 2>&1 >/dev/null </dev/null)
case "$out" in *"$esc["*) verdict ng "stderr 非終端機應關閉色碼" ;; *) verdict ok "stderr 非終端機關閉色碼" ;; esac

echo "[LIB v16] 語意色：只給標籤上色（PR-OPS-97）"
# tinted <片段>：只有 stderr 是終端機時跑片段，取 stderr。環境固定為可上色，不受執行環境的 TERM／NO_COLOR 影響（CI 的 TERM 是 dumb）。
tinted() {
  env NO_COLOR= TERM=xterm SKELETON_LIB=1 bash -c 'source "$1"; _is_tty() { [[ $1 == 2 ]]; }; color_init; eval "$2"' _ "$SK" "$1" 2>&1 >/dev/null </dev/null
}
expect "[PASS] 只有標籤是綠色" $'\033[32m[PASS]\033[0m 服務已啟動' "$(tinted 'pass 服務已啟動')"
expect "[WARN] 只有標籤是黃色" $'\033[33m[WARN]\033[0m 磁碟剩 10%' "$(tinted 'warn 磁碟剩 10%')"
expect "[FAIL] 只有標籤是紅色" $'\033[31m[FAIL]\033[0m 連線逾時' "$(tinted 'fail 連線逾時')"
expect "[SKIP] 不上色" "[SKIP] 已存在" "$(tinted 'skip 已存在')"
expect "總表的總計行不上色、重列的標籤上色" \
  "$(printf '總計：pass 0  fail 1  warn 1  skip 0\n  \033[33m[WARN]\033[0m w\n  \033[31m[FAIL]\033[0m f')" \
  "$(tinted 'ISSUES=("[WARN] w" "[FAIL] f"); N_FAIL=1; N_WARN=1; print_summary')"
out=$(env NO_COLOR= TERM=xterm SKELETON_LIB=1 bash -c 'source "$1"; _is_tty() { [[ $1 == 1 ]]; }; color_init; fail x' _ "$SK" 2>&1 >/dev/null </dev/null)
expect "只有 stdout 是終端機時不上色（2> log 不寫進色碼）" "[FAIL] x" "$out"

echo "[LIB v16] 等待記號：每個讀輸入的行以 ? 開頭（PR-OPS-98）"
q=$'\033[36m?\033[0m '
expect "confirm 以青色 ? 開頭" "${q}停止 web 服務？ [y/N] " "$(tinted 'confirm "停止 web 服務？"' 2>&1)"
contains "ask_value 以青色 ? 開頭" "$(tinted '_is_tty() { return 0; }; color_init; ask_value --flag --dir 要建在哪？ <<<"x"')" "${q}要建在哪？ "
contains "multiselect 的問句行以青色 ? 開頭" "$(tinted 'multiselect 挑哪些？ a b <<<"q"')" "${q}挑哪些？（例："
contains "select_one 的問句行以青色 ? 開頭" "$(tinted 'select_one 挑一個？ a b <<<"q"')" "${q}挑一個？（q 取消）"
contains "逐步模式的停點以青色 ? 開頭" "$(tinted 'STEP_ON=1; step 建立目錄 <<<""')" "${q}[Enter 執行"
case "$(tinted 'multiselect 挑哪些？ a b <<<"q"')" in *"$q輸入編號"*) verdict ng "輸入編號行不該加 ?" ;; *) verdict ok "輸入編號行不加 ?" ;; esac
out=$(lib 'confirm "停止？"' </dev/null 2>&1)
expect "無色時 ? 照樣印" "? 停止？ [y/N] " "$out"

echo "[LIB] 一表三用：table_rows、menu_items、run_menu"
expect "table_rows 恰為 hello、clean（說明行不算列）" "$(printf 'hello
clean')" "$(lib 'table_rows')"
miss=0
for n in $(lib 'table_rows'); do
  lib "declare -F cmd_${n//-/_} >/dev/null" || miss=1
done
expect "每個列都有對應的 cmd_ 函式" 0 "$miss"
expect "menu_items 行數等於 table_rows 加一列說明列" "$(($(lib 'table_rows' | wc -l) + 1))" "$(lib 'menu_items' | wc -l | tr -d ' ')"
out=$(lib 'run_menu' </dev/null 2>&1)
contains "選單有標題行「要做什麼？（q 取消）」" "$out" "要做什麼？（q 取消）"
contains "選單的輸入行是「輸入編號：」" "$out" "輸入編號："
case "$out" in *選擇編號*) verdict ng "選單不該再印「選擇編號」" ;; *) verdict ok "選單不再印「選擇編號」" ;; esac
out=$(printf '9\n\n' | lib 'run_menu' 2>&1)
contains "選單輸入越界編號說明後重問" "$out" "無效的選項：9"
out=$(printf '1\n1\n\n' | HELLO_DIR="$tmp/menu-out" lib '_is_tty() { return 0; }; run_menu --dry-run' 2>&1); rc=$?
expect "選單選 1 回 0" 0 "$rc"
contains "執行前印出等價指令" "$out" "skeleton.sh hello"
for a in q ""; do
  printf '%s\n' "$a" | lib 'run_menu' >/dev/null 2>&1; expect "選單輸入「$a」取消回 1" 1 $?
done
lib 'run_menu' </dev/null >/dev/null 2>&1; expect "選單 EOF 取消回 1" 1 $?

echo "[LIB v12] 子命令選單的 0 號列與子命令列同一套欄位，選它印 --help 再回選單"
out=$(lib 'run_menu' </dev/null 2>&1)
# help 補到名稱欄寬、標籤欄留空白，描述與 hello 列對齊
expect "選單最後一列是 0) help 顯示說明" "  0) help                顯示說明" "$(grep -E '^ +[0-9]+\) ' <<<"$out" | tail -n 1)"
contains "hello 列的描述在同一欄" "$out" "  1) hello               示範"
out=$(printf '0
q
' | HELLO_DIR="$tmp/menu-zero" lib '_is_tty() { return 0; }; run_menu' 2>&1); rc=$?
contains "選 0 印出 --help 全文" "$out" "結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤"
expect "選 0 之後重畫選單" 2 "$(grep -c '要做什麼？（q 取消）' <<<"$out" | tr -d ' ')"
expect "選 0 再 q 回 1" 1 "$rc"
case "$out" in *"→ "*) verdict ng "選 0 再 q 不該執行任何子命令" ;; *) verdict ok "選 0 再 q 不執行任何子命令" ;; esac
if [ -e "$tmp/menu-zero" ]; then verdict ng "選 0 再 q 不該建立目錄"; else verdict ok "選 0 再 q 沒有副作用"; fi

echo "[回歸] 審查發現的缺陷"
# 選單路徑不得吞掉子命令的失敗（函式在 || 左側時 errexit 失效）
printf '1\n1\n\n' | HELLO_DIR=/dev/null/x bash -c 'SKELETON_LIB=1; source "$1"; _is_tty() { return 0; }; run_menu' _ "$SK" >/dev/null 2>&1
[ $? -ne 0 ] && verdict ok "選單中子命令失敗會中止並回非 0" || verdict ng "選單吞掉了子命令的失敗"
# 腳本中途 cd 之後仍讀得到自己
out=$(cd "$(dirname "$SK")/.." && SKELETON_LIB=1 bash -c 'source ops-script/skeleton.sh; cd /; usage' 2>&1 | head -1)
contains "cd 之後 usage 仍可用" "$out" "用法"
# 含空白的名稱不得蒙混過子命令表
bash "$SK" "hello world" >/dev/null 2>&1 </dev/null; expect "含空白的子命令名回 2" 2 $?
printf 'yes\n' | lib 'confirm "繼續？"' >/dev/null 2>&1; expect "輸入 yes 回 0" 0 $?
lib 'die' >/dev/null 2>&1; expect "die 不帶參數仍回 1" 1 $?

echo "[LIB v2] multiselect（here-string 餵輸入；結果走 stdout、畫面走 stderr）"
# ms <輸入> [項目數]：設定 MS_OUT（stdout 的選取結果，逗號串接）與 MS_RC（multiselect 的結束碼）
ms() {
  local n=${2:-7} items=() i
  for ((i = 1; i <= n; i++)); do items+=("項目$i"); done
  lib "multiselect 標題 ${items[*]}" <<<"$1" >"$tmp/ms.out" 2>/dev/null; MS_RC=$?
  MS_OUT=$(paste -sd, "$tmp/ms.out")
}
ms $'1 3 5-7\n'; expect "「1 3 5-7」選中 1,3,5,6,7" "1,3,5,6,7" "$MS_OUT"
ms $'1 3 5-7\n'; expect "「1 3 5-7」確定回 0" 0 "$MS_RC"
ms $'A\n'; expect "「A」全選" "1,2,3,4,5,6,7" "$MS_OUT"
ms $'a\n'; expect "「a」全選" "1,2,3,4,5,6,7" "$MS_OUT"
ms $'a\nn\n2\n\n'; expect "a 之後 n 全不選、再選 2" "2" "$MS_OUT"
ms $'N\n3\n\n'; expect "大寫 N 全不選、再選 3" "3" "$MS_OUT"
ms $'a\n2 4\n\n'; expect "a 之後再輸入編號是切換（取消勾選）" "1,3,5,6,7" "$MS_OUT"
ms $'1\n1\n2\n\n'; expect "同一編號切換兩次回到未選" "2" "$MS_OUT"
ms $'0 8 99 2\n\n'; expect "越界編號忽略、其餘照算" "2" "$MS_OUT"
ms $'5-9\n\n'; expect "範圍中越界的部分忽略" "5,6,7" "$MS_OUT"
ms $'\n'; expect "空輸入取消：stdout 為空" "" "$MS_OUT"
ms $'\n'; expect "空輸入取消回 1" 1 "$MS_RC"
ms $'1\nn\n\n'; expect "全部取消勾選後 Enter 等於取消（stdout）" "" "$MS_OUT"
ms $'1\nn\n\n'; expect "全部取消勾選後 Enter 回 1" 1 "$MS_RC"
lib 'multiselect 標題 a b' </dev/null >/dev/null 2>&1; expect "EOF 取消回 1" 1 $?
out=$(lib 'multiselect 標題 a b' <<<$'1\n' 2>&1 >/dev/null); contains "畫面走 stderr" "$out" "標題"

echo "[LIB v13] multiselect --checked：預設勾選只是初始畫面，Enter 照目前勾選確定"
out=$(lib 'multiselect --checked "1 3" 標題 a b c' <<<$'\n' 2>/dev/null | paste -sd, -)
expect "預設勾選 1 3 直接 Enter 回 1,3" "1,3" "$out"
out=$(lib 'multiselect --checked "1 3" 標題 a b c' <<<$'\n' 2>&1 >/dev/null)
contains "預設勾選的列畫成 [x]" "$out" "  3) [x] c"
contains "沒預設的列畫成 [ ]" "$out" "  2) [ ] b"
out=$(lib 'multiselect --checked "1 3" 標題 a b c' <<<$'3\n\n' 2>/dev/null | paste -sd, -)
expect "預設勾選可以切掉" "1" "$out"
out=$(lib 'multiselect --checked "$1" 標題 a b c' $'2\n3' <<<$'\n' 2>/dev/null | paste -sd, -)
expect "換行分隔的預設（multiselect 自己的輸出）照收" "2,3" "$out"
lib 'multiselect --checked "1" 標題 a b' <<<$'2\nq\n\n' >"$tmp/ms.out" 2>/dev/null; rc=$?
expect "有預設時 q 取消回 1" 1 "$rc"
expect "q 取消時 stdout 為空" "" "$(cat "$tmp/ms.out")"
lib 'multiselect 標題 a b' <<<$'1\n Q \n' >/dev/null 2>&1; expect "大寫 Q（含前後空白）也取消" 1 $?
lib 'multiselect --checked "1" 標題 a b' </dev/null >/dev/null 2>&1; expect "有預設時 EOF 仍是取消" 1 $?
out=$(lib 'multiselect --checked "1 4" 標題 a b c' <<<$'1\n\n' 2>&1 >/dev/null); rc=$?
expect "預設編號越界回 1" 1 "$rc"
contains "越界訊息點名編號" "$out" "編號無效：4"
lib 'multiselect --checked "0" 標題 a b' <<<$'1\n\n' >/dev/null 2>&1; expect "預設編號 0 回 1" 1 $?
out=$(lib 'multiselect --checked "1 4" 標題 a b c' <<<$'\n' 2>&1 >/dev/null)
case "$out" in *"[ ]"*) verdict ng "預設編號越界時不該畫清單" ;; *) verdict ok "預設編號越界時不畫清單" ;; esac
contains "提示列出 q 取消" "$(lib 'multiselect 標題 a' <<<$'\n' 2>&1 >/dev/null)" "q 取消"

echo "[LIB v4] 清單格式：編號在前、標記在後、編號依項目數補齊寬度"
out=$(lib 'multiselect 標題 a b' <<<$'1\n\n' 2>&1 >/dev/null)
contains "未選的列是「  1) [ ] a」" "$out" "  1) [ ] a"
contains "選中的列是「  1) [x] a」" "$out" "  1) [x] a"
items10=(); for ((i = 1; i <= 10; i++)); do items10+=("項目$i"); done
out=$(lib "multiselect 標題 ${items10[*]}" <<<$'\n' 2>&1 >/dev/null)
contains "10 項時 9 號補一格空白" "$out" "   9) [ ] 項目9"
contains "10 項時 10 號不補" "$out" "  10) [ ] 項目10"
out=$(lib "multiselect 標題 a b c" <<<$'\n' 2>&1 >/dev/null)
contains "少於 10 項時編號不補空白" "$out" "  1) [ ] a"
out=$(menu_rows 'table_rows() { printf "n%s\n" 1 2 3 4 5 6 7 8 9 10; }')
contains "選單 10 列時 9 號補一格空白" "$out" "   9) n9"
contains "選單 10 列時 10 號不補" "$out" "  10) n10"
out=$(menu_rows)
contains "選單 1 列時編號不補空白" "$out" "  1) hello"

echo "[LIB] 選單行只答「做什麼、要不要確認」：無旗標、80 欄內；旗標細節留在 --help"
# disp_width <字串>：顯示寬度近似值 — 多位元組字元算 2 欄（CJK 與全形標點皆為 3 位元組）
disp_width() {
  local c b
  c=$(LC_ALL=C.UTF-8 bash -c 'printf %s "${#1}"' _ "$1")
  b=$(LC_ALL=C bash -c 'printf %s "${#1}"' _ "$1")
  echo $((c + (b - c) / 2))
}
# check_menu_lines <選單輸出>：每行不含旗標、不超過 80 欄；空輸出算失敗
check_menu_lines() {
  # 全形字不放進方括號：C locale 按位元組比對，（ 與 ： 共用前兩個位元組，會互相誤中
  local line flagged="" wide="" bracket="" starts="" prefix desc re='(^|[[:space:]]|（|\(|、|，|；|：|「|/)--?[A-Za-z]'
  # 選單行＝「  N) 名稱<空白>」＋標籤欄（[標籤] 或同寬空白）＋描述
  local row='^( *[0-9]+\) [a-z0-9-]+ +)(\[[^]]*\] )?(.*)$' br='（|\(|\['
  [ -n "$1" ] || { verdict ng "抓不到選單輸出"; return; }
  while IFS= read -r line; do
    [[ "$line" =~ $re ]] && flagged+="[$line]"
    (($(disp_width "$line") > 80)) && wide+="[$line]"
    [[ "$line" =~ $row ]] || { bracket+="[無法解析：$line]"; continue; }
    prefix="${BASH_REMATCH[1]}${BASH_REMATCH[2]}" desc="${BASH_REMATCH[3]}"
    [[ "$desc" =~ $br ]] && bracket+="[$line]"
    starts+="$(disp_width "$prefix")"$'\n'
  done <<<"$1"
  expect "選單行不含旗標" "" "$flagged"
  expect "選單行不超過 80 欄" "" "$wide"
  expect "描述欄不含括號" "" "$bracket"
  expect "各列描述起始欄位相同" 1 "$(printf '%s' "$starts" | sort -u | awk 'END { print NR }')"
}
check_menu_lines "$(menu_rows)"
# 標籤欄：有任一列有標籤時，其餘列補同寬空白；全表都沒有就不留欄（SELF 指向測試用的表）
printf '#/   alpha   甲\n#/   beta    [停機 提權] 乙\n' >"$tmp/table-mark"
printf '#/   alpha   甲\n' >"$tmp/table-plain"
out=$(menu_rows 'SELF=$1' "$tmp/table-mark")
contains "有標籤的列印出標籤" "$out" "  2) beta       [停機 提權] 乙"
contains "其餘列補同寬空白" "$out" "  1) alpha                  甲"
check_menu_lines "$out"
expect "全表沒有標籤時不留欄" "  1) alpha      甲" "$(menu_rows 'SELF=$1' "$tmp/table-plain")"
case "$(menu_rows)" in *"[需確認]"*) verdict ng "骨架不該再出現 [需確認]" ;; *) verdict ok "骨架選單沒有 [需確認]" ;; esac
out=$(bash "$SK" --help </dev/null 2>/dev/null)
contains "--help 仍說明 --pick" "$out" "--pick"
contains "--help 仍說明 --dry-run" "$out" "--dry-run"
contains "--help 寫出結束碼" "$out" "結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤"
contains "--help 的可重複值寫成 名稱[,名稱...]" "$out" "--pick 名稱[,名稱...]"
case "$out" in *…*) verdict ng "--help 的省略號用 ASCII ..." ;; *) verdict ok "--help 沒有 Unicode 省略號" ;; esac
case "$out" in *多選器*) verdict ng "--help 不該出現內部用語「多選器」" ;; *) verdict ok "--help 沒有內部用語「多選器」" ;; esac

echo "[LIB v2] step 與結果計數"
out=$(lib 'step 準備' 2>&1 >/dev/null); expect "step 在 stderr 印 == 標題" "== 準備" "$out"
out=$(lib 'step 準備' 2>/dev/null); expect "step 不碰 stdout" "" "$out"
out=$(lib 'pass 甲; fail 乙; warn 丙; skip 丁; print_summary' 2>&1 >/dev/null)
contains "pass 行" "$out" "[PASS] 甲"
contains "fail 行" "$out" "[FAIL] 乙"
contains "warn 行" "$out" "[WARN] 丙"
contains "skip 行" "$out" "[SKIP] 丁"
contains "總表計數" "$out" "總計：pass 1  fail 1  warn 1  skip 1"
out=$(lib 'print_summary' 2>&1 >/dev/null); contains "起始計數皆為 0" "$out" "總計：pass 0  fail 0  warn 0  skip 0"
out=$(lib 'pass a; pass b; fail 壞掉; warn 注意; print_summary' 2>&1 >/dev/null)
expect "總表重列 fail（原行加重列共兩次）" 2 "$(grep -c '壞掉' <<<"$out" | tr -d ' ')"
lib 'pass a; pass b; finish' >/dev/null 2>&1; expect "無 fail 時 finish 回 0" 0 $?
lib 'pass a; warn b; skip c; finish' >/dev/null 2>&1; expect "warn／skip 不影響 finish 回 0" 0 $?
lib 'pass a; fail b; finish' >/dev/null 2>&1; expect "有 fail 時 finish 回 1" 1 $?
lib 'finish' >/dev/null 2>&1; expect "零筆結果 finish 回 0" 0 $?

echo "[CLI v2] hello 用多選器與結果總表"
d2="$tmp/pick"
out=$(HELLO_DIR="$d2" bash "$SK" hello --pick alpha,gamma 2>&1 >/dev/null </dev/null); rc=$?
expect "--pick alpha,gamma 回 0" 0 "$rc"
[ -d "$d2/alpha" ] && [ -d "$d2/gamma" ] && [ ! -e "$d2/beta" ] && verdict ok "恰建立 alpha、gamma" || verdict ng "建立的目錄不符"
contains "總表 pass 2" "$out" "pass 2"
HELLO_DIR=/dev/null/x bash "$SK" hello --pick alpha >/dev/null 2>"$tmp/err" </dev/null; expect "建立失敗回 1" 1 $?
contains "失敗行出現在 stderr" "$(cat "$tmp/err")" "fail"
d3="$tmp/pick-dry"
out=$(HELLO_DIR="$d3" bash "$SK" hello --pick beta --dry-run 2>&1 </dev/null)
[ ! -e "$d3" ] && verdict ok "--pick 搭配 --dry-run 不建立" || verdict ng "--dry-run 不該建立目錄"
out=$(HELLO_DIR="$tmp/no-pick" bash "$SK" hello </dev/null 2>&1); expect "hello 無 --pick 且無終端機回 2" 2 $?
contains "hello 無終端機時點名 --pick" "$out" "改用 --pick"
out=$(HELLO_DIR="$tmp/bad-pick" bash "$SK" hello --pick delta </dev/null 2>&1); expect "--pick 不認得的名稱回 2" 2 $?
contains "--pick 錯誤點名不認得的名稱" "$out" "delta"
echo "[CLI v15] hello --dir：輸出目錄走 ask_value；--dir 優先於 HELLO_DIR"
d15="$tmp/dir-flag"
out=$(HELLO_DIR="$tmp/dir-env" bash "$SK" hello --dir "$d15" --pick alpha 2>&1 >/dev/null </dev/null); rc=$?
expect "--dir 回 0" 0 "$rc"
[ -d "$d15/alpha" ] && [ ! -e "$tmp/dir-env" ] && verdict ok "--dir 優先於 HELLO_DIR" || verdict ng "--dir 沒被採用"
out=$(env -u HELLO_DIR bash "$SK" hello --pick alpha 2>&1 </dev/null); rc=$?
expect "沒 --dir 沒 HELLO_DIR 沒終端機：結束碼 2" 2 "$rc"
contains "點名 --dir" "$out" "改用 --dir"
d16="$tmp/dir-ask"
out=$(cd "$tmp" && env -u HELLO_DIR SKELETON_LIB=1 bash -c 'source "$1"; _is_tty() { return 0; }; run_command hello' _ "$SK" 2>&1 >/dev/null <<<"$d16"$'\n1\n\n'); rc=$?
expect "終端機上問目錄再挑項目：回 0" 0 "$rc"
[ -d "$d16/alpha" ] && verdict ok "建在問來的目錄" || verdict ng "沒建在問來的目錄"
contains "目錄提問說明用途" "$out" "要建在哪個目錄"
contains "目錄提問顯示預設輸入" "$out" "[./hello-out]"
q_at=${out%%要建在哪個目錄*}
contains "提問在步驟標題之後" "$q_at" "== 建立目錄"
contains "目錄提問寫明 clean 要帶同一個 --dir" "$out" "之後 clean 要帶同一個 --dir 才清得到"
echo "[LIB v2] hello 的選單路徑（覆寫 _is_tty 模擬終端機）"
d4="$tmp/menu-pick"
out=$(HELLO_DIR="$d4" SKELETON_LIB=1 bash -c 'source "$1"; _is_tty() { return 0; }; cmd_hello' _ "$SK" 2>&1 >/dev/null <<<$'2\n\n'); rc=$?
expect "選單路徑回 0" 0 "$rc"
[ -d "$d4/beta" ] && [ ! -e "$d4/alpha" ] && [ ! -e "$d4/gamma" ] && verdict ok "只建立被選的 beta" || verdict ng "選單路徑建立的目錄不符"
contains "選單路徑出現總表" "$out" "總計：pass 1"
HELLO_DIR="$tmp/menu-cancel" SKELETON_LIB=1 bash -c 'source "$1"; _is_tty() { return 0; }; cmd_hello' _ "$SK" >/dev/null 2>&1 <<<$'\n'
expect "選單取消回 1" 1 $?
[ ! -e "$tmp/menu-cancel" ] && verdict ok "選單取消不建立" || verdict ng "選單取消卻建立了目錄"
echo "[LIB v13] hello 的多選器預設勾選已存在的目錄"
d5="$tmp/menu-default"; mkdir -p "$d5/gamma"
out=$(HELLO_DIR="$d5" lib "_is_tty() { return 0; }; run_command hello --dry-run" 2>&1 >/dev/null <<<$'\n'); rc=$?
contains "已存在的 gamma 畫成 [x]" "$out" "3) [x] gamma"
contains "不存在的 alpha 畫成 [ ]" "$out" "1) [ ] alpha"
contains "直接 Enter 選定預設的 gamma" "$out" "總計：pass 1"
out=$(HELLO_DIR="$d5" lib "_is_tty() { return 0; }; finish() { print_resume; exit 0; }; run_command hello --dry-run" 2>&1 >/dev/null <<<$'\n')
contains "直接 Enter 選定預設，照常補登 --pick" "$out" "--pick gamma"

echo "[回歸 v2] 審查發現的缺陷"
# 輸入行不得依目前目錄的檔名做 glob 展開
mkdir -p "$tmp/globdir" && : >"$tmp/globdir/2" && : >"$tmp/globdir/a"
out=$(cd "$tmp/globdir" && SKELETON_LIB=1 bash -c 'source "$1"; multiselect T a b c' _ "$SK" 2>/dev/null <<<$'*\n\n' | paste -sd, -)
expect "輸入 * 不會被展開成檔名" "" "$out"
# 巨大範圍夾進 1..n，結果正確（不靠跑完迴圈）
ms $'1-999999\n\n' 3; expect "範圍 1-999999 只切換 1..3" "1,2,3" "$MS_OUT"
# --pick 的空值不得靜默成功
HELLO_DIR="$tmp/pv" bash "$SK" hello --pick , >/dev/null 2>&1 </dev/null; expect "--pick , 回 2" 2 $?
HELLO_DIR="$tmp/pv" bash "$SK" hello --pick "" >/dev/null 2>&1 </dev/null; expect "--pick 空字串回 2" 2 $?
out=$(HELLO_DIR="$tmp/pv" bash "$SK" hello --pick "" 2>&1 </dev/null); contains "--pick 空字串訊息指向 --pick" "$out" "--pick"
out=$(cd "$tmp/globdir" && HELLO_DIR="$tmp/globdir/out" bash "$SK" hello --pick '*' 2>&1 </dev/null); rc=$?
expect "--pick * 不被展開、回 2" 2 "$rc"

echo "[LIB v3] pick_by_name：名稱整串精確比對，輸出與 multiselect 同形"
# pn <值>：設定 PN_OUT（stdout 的編號，逗號串接）與 PN_RC
pn() {
  lib 'pick_by_name --pick "$1" alpha beta gamma' "$1" >"$tmp/pn.out" 2>"$tmp/pn.err"; PN_RC=$?
  PN_OUT=$(paste -sd, "$tmp/pn.out")
}
pn 'gamma,alpha'; expect "輸出遞增，不照輸入順序" "1,3" "$PN_OUT"
pn 'beta,beta'; expect "重複的名稱只出現一次" "2" "$PN_OUT"
pn 'alpha beta'; expect "含空白的整串不得對上兩個項目（回 2）" 2 "$PN_RC"
pn 'alpha beta'; expect "含空白的整串 stdout 為空" "" "$PN_OUT"
pn 'Alpha'; expect "大小寫不同回 2" 2 "$PN_RC"
pn '1'; expect "編號不再被接受（回 2）" 2 "$PN_RC"
pn 'alph'; expect "前綴不算對上（回 2）" 2 "$PN_RC"
pn $'alpha\nbeta gamma'; expect "值含換行不得只看第一行（回 2）" 2 "$PN_RC"
pn 'alpha,,beta'; expect "中間的空名稱回 2" 2 "$PN_RC"
pn 'alpha,'; expect "結尾的空名稱回 2（與 PowerShell 一致）" 2 "$PN_RC"
pn 'alpha,,'; expect "結尾連續空名稱回 2" 2 "$PN_RC"
pn 'delta'; contains "可用的名稱以逗號串接，和輸入格式一致" "$(cat "$tmp/pn.err")" "alpha,beta,gamma"
for v in "alpha beta" "Alpha" "1" "alph" "alpha," $'alpha\nbeta'; do
  HELLO_DIR="$tmp/pv" bash "$SK" hello --pick "$v" >/dev/null 2>&1 </dev/null; expect "CLI --pick「${v//$'\n'/\\n}」回 2" 2 $?
done
pn 'delta'; contains "錯誤訊息列出可用的名稱" "$(cat "$tmp/pn.err")" "alpha"

echo "[LIB v6] select_one：輸入有效編號即選定；Enter、q、EOF 取消；無效輸入說明後重問"
# so <輸入> [項目數]：設定 SO_OUT（stdout）、SO_ERR（畫面）與 SO_RC
so() {
  local n=${2:-3} items=() i
  for ((i = 1; i <= n; i++)); do items+=("項目$i"); done
  lib "select_one 標題 ${items[*]}" <<<"$1" >"$tmp/so.out" 2>"$tmp/so.err"; SO_RC=$?
  SO_OUT=$(cat "$tmp/so.out") SO_ERR=$(cat "$tmp/so.err")
}
so $'2\n'; expect "輸入 2 選中 2" "2" "$SO_OUT"
so $'2\n'; expect "選定回 0" 0 "$SO_RC"
so $' 3 \n'; expect "前後空白不影響" "3" "$SO_OUT"
so $'02\n'; expect "前導 0 照十進位算" "2" "$SO_OUT"
for a in "" q Q; do
  so "$a"$'\n'; expect "輸入「$a」取消回 1" 1 "$SO_RC"
  expect "輸入「$a」取消時 stdout 為空" "" "$SO_OUT"
done
lib 'select_one 標題 a b' </dev/null >/dev/null 2>&1; expect "EOF 取消回 1" 1 $?
so $'0\n2\n'; expect "越界之後重問、再選 2" "2" "$SO_OUT"
contains "越界時說明" "$SO_ERR" "無效的選項：0"
expect "重問時重畫標題" 2 "$(grep -c '標題（q 取消）' <<<"$SO_ERR" | tr -d ' ')"
so $'4\n\n'; expect "超過項目數不選、Enter 取消回 1" 1 "$SO_RC"
so $'1 2\n\n'; expect "一次給兩個編號不算選定" "" "$SO_OUT"
contains "一次給兩個編號時說明" "$SO_ERR" "無效的選項：1 2"
so $'x\n\n'; contains "看不懂的輸入說明" "$SO_ERR" "無效的選項：x"
so $'\n'; contains "標題行帶取消說明" "$SO_ERR" "標題（q 取消）"
contains "清單列沒有勾選框" "$SO_ERR" "  1) 項目1"
contains "輸入行是「輸入編號：」" "$SO_ERR" "輸入編號："
so $'\n' 10; contains "10 項時 9 號補一格空白" "$SO_ERR" "   9) 項目9"

echo "[LIB v12] select_one --help-with：最後一項畫成 0 號列，0 印說明、重畫清單，永遠不回傳 0"
# soh <輸入> [項目數]：同 so，但開說明參數、多帶一項「說明列」；說明函式 hh 只印一行標記
soh() {
  local n=${2:-3} items=() i
  for ((i = 1; i <= n; i++)); do items+=("項目$i"); done
  lib 'hh() { echo HELP-MARK; }; select_one --help-with hh 標題 "$@"' "${items[@]}" 說明列 \
    <<<"$1" >"$tmp/so.out" 2>"$tmp/so.err"; SO_RC=$?
  SO_OUT=$(cat "$tmp/so.out") SO_ERR=$(cat "$tmp/so.err")
}
soh $'0\n2\n'; expect "輸入 0 之後再選 2，stdout 只有 2" "2" "$SO_OUT"
contains "輸入 0 印出說明" "$SO_ERR" "HELP-MARK"
expect "印完說明重畫標題" 2 "$(grep -c '標題（q 取消）' <<<"$SO_ERR" | tr -d ' ')"
soh $'\n'; contains "最後一項畫成 0 號列" "$(tail -n 2 <<<"$SO_ERR" | head -n 1)" "  0) 說明列"
expect "說明列只畫一次、不佔編號" "1:0" "$(grep -c '說明列' <<<"$SO_ERR"):$(grep -c '4)' <<<"$SO_ERR")"
soh $'4\n\n'; contains "說明列不佔編號，4 是無效的選項" "$SO_ERR" "無效的選項：4"
soh $'\n' 10; contains "10 項時 0 號補一格空白" "$SO_ERR" "   0) 說明列"
for a in 00 " 0 "; do
  soh "$a"$'\n\n'; contains "輸入「$a」也算 0" "$SO_ERR" "HELP-MARK"
done
soh $'0\n\n'; expect "0 之後取消，回 1" 1 "$SO_RC"
expect "0 之後取消，stdout 為空" "" "$SO_OUT"
so $'\n'; case "$SO_ERR" in *"0) "*) verdict ng "沒開說明參數不該畫 0 號列" ;; *) verdict ok "沒開說明參數不畫 0 號列" ;; esac

echo "[LIB v6] pick_one_by_name：pick_by_name 的單選版"
# po <值>：設定 PO_OUT、PO_ERR 與 PO_RC
po() {
  lib 'pick_one_by_name --target "$1" alpha beta gamma' "$1" >"$tmp/po.out" 2>"$tmp/po.err"; PO_RC=$?
  PO_OUT=$(cat "$tmp/po.out") PO_ERR=$(cat "$tmp/po.err")
}
po beta; expect "beta 選中 2" "2" "$PO_OUT"
po beta; expect "單一名稱回 0" 0 "$PO_RC"
po alpha,gamma; expect "兩個名稱回 2" 2 "$PO_RC"
po alpha,gamma; expect "兩個名稱時 stdout 為空" "" "$PO_OUT"
po alpha,gamma; contains "兩個名稱時說明只能選一個" "$PO_ERR" "--target 只能選一個"
po delta; expect "不認得的名稱回 2" 2 "$PO_RC"
po delta; contains "不認得的名稱列出可用的名稱" "$PO_ERR" "alpha,beta,gamma"
po ''; expect "空值回 2" 2 "$PO_RC"

echo "[結構 v6] ops-lib 以外不自己讀編號"
outside=$(awk '/^# ---- BEGIN ops-lib/{f=1} !f{print} /^# ---- END ops-lib ----$/{f=0}' "$SK")
expect "ops-lib 區段外沒有自製的編號提示" "" "$(grep -nE 'printf .*編號|^[[:space:]]*(IFS=[^ ]* )?read ' <<<"$outside")"

echo "[LIB v8] 逐步模式：step 在停點前印標題與說明，讀 stdin、寫 stderr"
tty0='_is_tty() { return 0; }'
S3="$tty0; enable_step_mode; step 甲 說明一 說明二; pass 甲; step 乙 乙說明; pass 乙; step 丙; pass 丙; finish"
out=$(lib "$S3" 2>&1 >/dev/null <<<$'\n\n\n'); rc=$?
expect "三步都按 Enter 跑完回 0" 0 "$rc"
contains "標題帶流水號 1" "$out" "== 步驟 1：甲"
contains "標題帶流水號 2" "$out" "== 步驟 2：乙"
contains "標題帶流水號 3" "$out" "== 步驟 3：丙"
contains "說明行照印" "$out" "說明二"
contains "三步都 pass" "$out" "pass 3"
out=$(lib "$S3" 2>&1 >/dev/null <<<$'a\n'); rc=$?
expect "a 之後不再停（只餵一個 a）回 0" 0 "$rc"
contains "a 之後仍印第 2 步標題" "$out" "== 步驟 2：乙"
contains "a 之後仍印第 2 步說明" "$out" "乙說明"
contains "a 之後仍印第 3 步標題" "$out" "== 步驟 3：丙"
contains "a 之後三步都執行" "$out" "pass 3"
out=$(lib "$S3" 2>&1 >/dev/null <<<$'\nq\n'); rc=$?
expect "q 回 1" 1 "$rc"
contains "q 先印總表（第 1 步已 pass）" "$out" "總計：pass 1"
contains "q 點名停在步驟 2 之前" "$out" "停在步驟 2"
case "$out" in *"== 步驟 3"*) verdict ng "q 之後不該再進第 3 步" ;; *) verdict ok "q 之後不再往下" ;; esac
case "$out" in *"[PASS] 乙"*) verdict ng "q 停下的那步不該執行" ;; *) verdict ok "q 停下的那步沒執行" ;; esac
out=$(lib "$S3" 2>&1 >/dev/null </dev/null); rc=$?
expect "EOF 等同 q 回 1" 1 "$rc"
contains "EOF 點名停在步驟 1 之前" "$out" "停在步驟 1"
out=$(lib "$S3" 2>&1 >/dev/null <<<$'s\nskip\ny\nzzz\n\n\n\n'); rc=$?
expect "s／skip／y／雜訊皆重問、最後仍能跑完" 0 "$rc"
contains "重問後第 1 步照常執行" "$out" "[PASS] 甲"
out=$(lib "$S3" 2>&1 >/dev/null <<<$'s\nq\n')
case "$out" in *"[PASS] 甲"*) verdict ng "s 被當成執行" ;; *) verdict ok "s 重問、不執行" ;; esac
out=$(lib "$S3" 2>&1 >/dev/null </dev/null)
case "$out" in *"步驟 2：乙"*) verdict ng "開跑前出現總覽" ;; *) verdict ok "停在第 1 步時沒有後續步驟的總覽" ;; esac
out=$(lib "$S3" 2>/dev/null <<<$'\n\n\n'); expect "逐步模式不碰 stdout" "" "$out"
printf a | lib "$S3" >/dev/null 2>&1; expect "最後一行沒有換行的 a 仍算 a（回 0）" 0 $?

echo "[LIB v8] 不帶逐步模式：說明行不印，輸出同 v7"
out=$(lib 'step 甲 說明一 說明二' 2>&1 >/dev/null); expect "有說明行也只印 == 標題" "== 甲" "$out"
out=$(lib 'step 甲' 2>&1 >/dev/null </dev/null); expect "只給標題時同 v7" "== 甲" "$out"
out=$(HELLO_DIR="$tmp/v7" bash "$SK" hello --pick alpha 2>&1 </dev/null)
case "$out" in *"步驟 1"*) verdict ng "未帶 --step 卻印流水號" ;; *) verdict ok "未帶 --step 不印流水號" ;; esac
case "$out" in *"同名目錄"*) verdict ng "未帶 --step 卻印說明行" ;; *) verdict ok "未帶 --step 不印說明行" ;; esac

echo "[LIB v8] 兩道閘門分開：Enter 不能代替確認"
out=$(lib "$tty0; enable_step_mode; step 甲; confirm 要做嗎 && echo CONFIRMED" 2>&1 <<<$'\ny\n')
contains "先 Enter 再 y 才確認" "$out" "CONFIRMED"
out=$(lib "$tty0; enable_step_mode; step 甲; confirm 要做嗎 && echo CONFIRMED" 2>&1 <<<$'y\n\n\n')
case "$out" in *CONFIRMED*) verdict ng "Enter 停點的 y 被當成確認" ;; *) verdict ok "Enter 停點輸入 y 不算確認（重問）" ;; esac
out=$(lib "$tty0; YES=1; enable_step_mode; step 甲; ((YES)) || confirm x; echo AFTER" 2>&1 <<<$'y\n\n')
contains "有 -y 時 Enter 停點仍會停（y 被重問）" "$out" "AFTER"
out=$(lib "$tty0; YES=1; enable_step_mode; step 甲; echo AFTER" 2>&1 </dev/null)
case "$out" in *AFTER*) verdict ng "有 -y 仍要停在 Enter 停點" ;; *) verdict ok "有 -y 仍停在 Enter 停點（EOF 即離開）" ;; esac

echo "[CLI v8] hello --step"
d8="$tmp/step-none"
out=$(HELLO_DIR="$d8" bash "$SK" hello --step --pick alpha 2>&1 </dev/null); rc=$?
expect "沒有終端機結束碼 2" 2 "$rc"
contains "訊息點名 --step" "$out" "--step"
[ ! -e "$d8" ] && verdict ok "沒終端機時什麼都不做" || verdict ng "沒終端機卻建立了目錄"
d9="$tmp/step-ok"
out=$(HELLO_DIR="$d9" lib "$tty0; cmd_hello --step --pick alpha,beta" 2>&1 >/dev/null <<<$'\n'); rc=$?
expect "hello --step 能跑完" 0 "$rc"
contains "hello 的步驟帶說明行" "$out" "同名目錄"
[ -d "$d9/alpha" ] && [ -d "$d9/beta" ] && verdict ok "hello --step 真的建立" || verdict ng "hello --step 沒建立目錄"
d10="$tmp/step-dry"
out=$(HELLO_DIR="$d10" lib "$tty0; cmd_hello --step --pick alpha --dry-run" 2>&1 <<<$'\n'); rc=$?
expect "--step 搭配 --dry-run 回 0" 0 "$rc"
contains "--dry-run 仍印將執行的指令" "$out" "+ mkdir"
[ ! -e "$d10" ] && verdict ok "--step 搭配 --dry-run 不建立" || verdict ng "--dry-run 不該建立目錄"

echo "[LIB v8] 唯一參數 --step 進選單並轉交"
d11="$tmp/menu-step"
out=$(HELLO_DIR="$d11" lib "$tty0; main --step" 2>&1 <<<$'1\n\n1\n\n'); rc=$?
expect "main --step 選單走完回 0" 0 "$rc"
contains "等價指令帶 --step" "$out" "→ skeleton.sh hello --step"
contains "選定的子命令以逐步模式執行" "$out" "== 步驟 1："
lib "$tty0; main --step extra" >/dev/null 2>&1 <<<$'1\n'; expect "--step 加其他參數回 2" 2 $?
bash "$SK" --step >/dev/null 2>&1 </dev/null; expect "沒有終端機的 --step 回 2" 2 $?

echo "[LIB v8] 繼續指令：停下時印、做完不印、走 stderr"
f8="$tmp/plainfile"; : >"$f8"
# 停在逐步模式的 q／EOF
out=$(HELLO_DIR="$tmp/r-q" lib "$tty0; run_command hello --step --pick alpha,gamma" 2>&1 >/dev/null <<<$'q\n'); rc=$?
contains "q 印繼續指令" "$out" "→ skeleton.sh hello --step --pick alpha,gamma"
expect "q 仍回 1" 1 "$rc"
out=$(HELLO_DIR="$tmp/r-eof" lib "$tty0; run_command hello --step --pick alpha" 2>&1 >/dev/null </dev/null)
contains "EOF 印繼續指令" "$out" "→ skeleton.sh hello --step --pick alpha"
# finish 有 fail（任何模式）
out=$(HELLO_DIR="$f8" bash "$SK" hello --pick alpha 2>&1 >/dev/null </dev/null); rc=$?
contains "fail 時印繼續指令" "$out" "→ skeleton.sh hello --pick alpha"
expect "fail 仍回 1" 1 "$rc"
# 正常做完不印；stdout 不變
out=$(HELLO_DIR="$tmp/r-ok" bash "$SK" hello --pick alpha 2>&1 >/dev/null </dev/null)
case "$out" in *"→ "*) verdict ng "正常做完不該印繼續指令" ;; *) verdict ok "正常做完不印繼續指令" ;; esac
out=$(HELLO_DIR="$f8" bash "$SK" hello --pick alpha 2>/dev/null </dev/null)
expect "fail 時 stdout 只有 + 指令" "+ mkdir -p -- $f8/alpha" "$out"
out=$(HELLO_DIR="$tmp/r-q2" lib "$tty0; run_command hello --step --pick alpha" 2>/dev/null <<<$'q\n')
expect "q 時 stdout 為空" "" "$out"
# 沒有記下子命令（例如 manage.sh 的分派）就什麼都不印，且 -u 下不崩
out=$(lib 'N_FAIL=1; print_resume' 2>&1); rc=$?
expect "沒記下子命令時 print_resume 靜默" "" "$out"
expect "沒記下子命令時不崩" 0 "$rc"

echo "[LIB v8] 繼續指令：原參數與 -y"
probe="$tmp/probe.sh"
printf '#/   probe   測試用\n' >"$probe"
PRE="$tty0; SELF=$probe; cmd_probe() { fail x; finish; }"
out=$(lib "$PRE; run_command probe 'a b' --flag" 2>&1 >/dev/null </dev/null)
contains "含空白的參數保住引號" "$out" "→ skeleton.sh probe a\ b --flag"
out=$(lib "$PRE; YES=1; confirm x <<<y >/dev/null 2>&1; run_command probe --flag" 2>&1 >/dev/null </dev/null)
case "$out" in *" -y"*) verdict ng "原參數沒有 -y 卻帶了 -y" ;; *) verdict ok "原參數沒有 -y 就不帶 -y（即使 YES=1）" ;; esac
out=$(lib "$PRE; YES=1; run_command probe -y --flag" 2>&1 >/dev/null </dev/null)
contains "原參數有 -y 才帶 -y" "$out" "→ skeleton.sh probe -y --flag"

echo "[LIB v8] 繼續指令：互動挑選以 resume_arg 補登 --pick，照指令重跑"
out=$(HELLO_DIR="$f8" lib "$tty0; run_command hello" 2>&1 >/dev/null <<<$'1 3\n\n'); rc=$?
contains "互動挑選後補登 --pick" "$out" "→ skeleton.sh hello --pick alpha,gamma"
cmdline=$(sed -n 's/^→ skeleton\.sh hello //p' <<<"$out")
d12="$tmp/rerun"; mkdir -p "$d12/alpha" "$d12/gamma"
# shellcheck disable=SC2086 # 繼續指令的參數本身不含空白
HELLO_DIR="$d12" bash "$SK" hello $cmdline >/dev/null 2>&1 </dev/null; expect "照繼續指令重跑（不進多選器、目錄已存在）回 0" 0 $?
out=$(HELLO_DIR="$tmp/r-step2" lib "$tty0; run_command hello --step" 2>&1 >/dev/null <<<$'q\n')
case "$out" in *"--pick"*) verdict ng "停點在提問之前，q 不該帶 --pick" ;; *) verdict ok "逐步模式先停點後提問：q 時還沒問，不補登" ;; esac
HELLO_DIR="$d12" lib "$tty0; run_command hello --step --pick alpha,gamma" >/dev/null 2>&1 <<<$'\n'; expect "逐步模式的繼續指令照樣重跑回 0" 0 $?

echo "[CLI+LIB] PR-OPS-24、38：標籤集合鎖定；--help 與選單的標籤文字完全相等"
help_out=$(bash "$SK" --help </dev/null 2>/dev/null)
help_clean=$(sed -n 's/^  clean  *\(\[[^]]*\]\).*$/\1/p' <<<"$help_out")
menu_clean=$(menu_rows | sed -n 's/^ *[0-9]*) clean  *\(\[[^]]*\]\).*$/\1/p')
expect "clean 在 --help 的標籤是 [刪資料]" "[刪資料]" "$help_clean"
expect "clean 在選單的標籤與 --help 一字不差" "$help_clean" "$menu_clean"
expect "hello 在 --help 沒有標籤" "" "$(sed -n 's/^  hello  *\(\[[^]]*\]\).*$/\1/p' <<<"$help_out")"
expect "hello 在選單沒有標籤" "" "$(menu_rows | sed -n 's/^ *[0-9]*) hello  *\(\[[^]]*\]\).*$/\1/p')"
# 描述起始欄位：--help 的兩列也要對齊
hw=$(disp_width "$(sed -nE 's/^(  hello +).*$/\1/p' <<<"$help_out")")
cw=$(disp_width "$(sed -nE 's/^(  clean +(\[[^]]*\] )?).*$/\1/p' <<<"$help_out")")
expect "--help 兩列描述起始欄位相同" "$cw" "$hw"
printf '#/   a   [慢 rebuild 停服務] x\n#/   b   y\n' >"$tmp/table-order"
out=$(menu_rows 'SELF=$1' "$tmp/table-order")
contains "PR-OPS-70：標籤照宣告順序原樣印出" "$out" "[慢 rebuild 停服務] x"
check_menu_lines "$out"
printf '#/   alpha   甲\n#/   beta    [db 停機] 乙\n' >"$tmp/table-ascii"
out=$(menu_rows 'SELF=$1' "$tmp/table-ascii")
contains "中英混排的標籤欄：其餘列補到同寬" "$out" "  1) alpha$(printf '%16s' '')甲"
check_menu_lines "$out"

echo "[LIB] PR-OPS-81：任何詞都是合法標籤"
printf '#/   a   [危險 實驗性] x\n' >"$tmp/table-free"
out=$(lib 'SELF=$1; cmd_a() { echo RAN; }; run_command a' "$tmp/table-free" 2>&1 </dev/null); rc=$?
expect "執行掛任意詞的子命令結束碼 0" 0 "$rc"
contains "掛任意詞的子命令照常執行" "$out" "RAN"
contains "畫選單照常印出任意詞" "$(menu_rows 'SELF=$1' "$tmp/table-free")" "[危險 實驗性] x"

echo "[LIB] PR-OPS-72～74：confirm_change"
printf '#/   probe   [停機 刪資料] x\n' >"$tmp/table-ct"
CT='_is_root() { return 0; }; SELF=$1; cmd_probe() { confirm_change "這會停掉服務，確定？" && echo PASSED; }'
out=$(lib "$CT; YES=1; run_command probe" "$tmp/table-ct" 2>&1 </dev/null); rc=$?
expect "-y 時 confirm_change 通過" 0 "$rc"
contains "-y 時印 PASSED" "$out" "PASSED"
case "$out" in *"[y/N]"*) verdict ng "-y 時不該提問" ;; *) verdict ok "-y 時不提問" ;; esac
out=$(lib "$CT; run_command probe" "$tmp/table-ct" 2>&1 </dev/null); rc=$?
expect "沒有 -y 沒有終端機結束碼 2" 2 "$rc"
contains "訊息點名 -y" "$out" "-y"
out=$(lib "$CT; $tty0; run_command probe" "$tmp/table-ct" 2>&1 <<<y)
contains "提示就是作者寫的字" "$out" "這會停掉服務，確定？ [y/N]"
case "$out" in *刪資料*) verdict ng "提示不該從標籤組字" ;; *) verdict ok "提示不從標籤組字" ;; esac
contains "答 y 通過" "$out" "PASSED"
for a in n "" yes YES; do
  out=$(lib "$CT; $tty0; run_command probe" "$tmp/table-ct" 2>&1 <<<"$a")
  case "$a" in
    yes | YES) contains "答「$a」通過" "$out" "PASSED" ;;
    *) case "$out" in *PASSED*) verdict ng "答「$a」不該通過" ;; *) verdict ok "答「$a」不通過（預設 No）" ;; esac ;;
  esac
done
out=$(lib "$CT; $tty0; run_command probe" "$tmp/table-ct" 2>&1 </dev/null)
case "$out" in *PASSED*) verdict ng "EOF 不該通過" ;; *) verdict ok "EOF 視同 No" ;; esac

echo "[LIB] PR-OPS-75：run 不檢查確認"
printf '#/   probe   [覆寫 刪資料] x\n' >"$tmp/table-run"
RN='_is_root() { return 0; }; SELF=$1; f=$2'
mk() { rm -f "$tmp/flag"; }
mk; lib "$RN; cmd_probe() { run 0 touch \"\$f\"; }; run_command probe" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 </dev/null; rc=$?
expect "掛標籤、沒確認就 run：結束碼 0" 0 "$rc"
[ -e "$tmp/flag" ] && verdict ok "掛標籤、沒確認就 run：指令照常執行" || verdict ng "run 依標籤擋了指令"
mk; out=$(lib "$RN; cmd_probe() { run 1 touch \"\$f\"; }; run_command probe" "$tmp/table-run" "$tmp/flag" 2>/dev/null </dev/null); rc=$?
expect "--dry-run 只印指令" "+ touch $tmp/flag" "$out"
[ ! -e "$tmp/flag" ] && verdict ok "--dry-run 不執行" || verdict ng "--dry-run 竟執行了"

echo "[CLI+LIB] PR-OPS-78：clean"
cd_="$tmp/clean-d"; rm -rf "$cd_"; mkdir -p "$cd_/alpha" "$cd_/gamma"
out=$(HELLO_DIR="$cd_" lib "$tty0; run_command clean" 2>&1 <<<n); rc=$?
expect "終端機答 n：結束碼 1" 1 "$rc"
contains "提示先講原因再問" "$out" "以上是 hello 建立的示範目錄，刪了無法復原。刪除？ [y/N]"
before=${out%%以上是 hello 建立的示範目錄*}
contains "目錄清單在提示之前" "$before" "$cd_/alpha"
contains "確認在步驟標題之後" "$before" "== 刪除目錄"
[ -d "$cd_/alpha" ] && [ -d "$cd_/gamma" ] && verdict ok "答 n 什麼都沒刪" || verdict ng "答 n 卻刪了東西"
out=$(HELLO_DIR="$cd_" bash "$SK" clean 2>&1 </dev/null); rc=$?
expect "無 -y 無終端機結束碼 2" 2 "$rc"
before=${out%%需要確認*}
contains "目錄清單在 -y 錯誤之前" "$before" "$cd_/alpha"
contains "錯誤點名 -y" "$out" "-y"
[ -d "$cd_/alpha" ] && verdict ok "無 -y 什麼都沒刪" || verdict ng "無 -y 卻刪了東西"
out=$(HELLO_DIR="$cd_" bash "$SK" clean --dry-run 2>/dev/null </dev/null); rc=$?
expect "clean --dry-run 沒終端機也沒 -y 仍回 0" 0 "$rc"
contains "--dry-run 的 stdout 有 + rm" "$out" "+ rm -rf -- $cd_/alpha"
[ -d "$cd_/alpha" ] && verdict ok "--dry-run 不刪" || verdict ng "--dry-run 竟刪了"
out=$(HELLO_DIR="$cd_" bash "$SK" clean -y 2>/dev/null </dev/null); rc=$?
expect "clean -y 回 0" 0 "$rc"
contains "-y 的 stdout 有 + rm" "$out" "+ rm -rf -- $cd_/gamma"
[ ! -e "$cd_/alpha" ] && [ ! -e "$cd_/gamma" ] && verdict ok "-y 真的刪除" || verdict ng "-y 沒刪乾淨"
echo "[CLI v15] PR-OPS-96：clean --dir 優先於 HELLO_DIR"
cdd="$tmp/clean-dir"; rm -rf "$cdd" "$cd_"; mkdir -p "$cdd/beta" "$cd_/beta"
out=$(HELLO_DIR="$cd_" bash "$SK" clean --dir "$cdd" -y 2>/dev/null </dev/null); rc=$?
expect "clean --dir -y 回 0" 0 "$rc"
[ ! -e "$cdd/beta" ] && [ -d "$cd_/beta" ] && verdict ok "只清 --dir 指的目錄" || verdict ng "clean 沒照 --dir 清"

echo "[LIB v15] ask_value：旗標有值只檢查、沒值就在終端機提問"
out=$(lib 'ask_value --flag --dir --value /srv/a "要寫到哪個目錄？"; printf "%s" "$ASK_VALUE"' 2>"$tmp/err" </dev/null); rc=$?
expect "旗標有值：結束碼 0" 0 "$rc"
expect "旗標有值：ASK_VALUE 就是旗標值" "/srv/a" "$out"
expect "旗標有值：不提問" "" "$(cat "$tmp/err")"
out=$(lib 'RESUME_CMD=probe; ask_value --flag --dir --value /srv/a "要寫到哪個目錄？"; print_resume' 2>&1 </dev/null)
expect "旗標有值：不補登" "→ ${SK##*/} probe" "$out"
AV='need_dir() { [ -d "$1" ] || { echo "目錄不存在：$1"; return 1; }; }; RESUME_CMD=probe'
out=$(lib "$AV"'; ask_value --flag --dir --value /nope --check need_dir "要寫到哪個目錄？"' 2>&1 </dev/null); rc=$?
expect "旗標值不合格：結束碼 2" 2 "$rc"
contains "旗標值不合格：點名旗標" "$out" "--dir 的值無效：/nope"
contains "旗標值不合格：附上檢查函式的理由" "$out" "目錄不存在：/nope"
out=$(lib "$AV"'; ask_value --flag --dir --value "" --default /srv "要寫到哪個目錄？"' 2>&1 </dev/null); rc=$?
expect "沒值沒終端機：結束碼 2（預設輸入不採用）" 2 "$rc"
contains "沒值沒終端機：修法點名旗標" "$out" "改用 --dir 指定"
# av <stdin>：終端機上沒給旗標值，問完印 ASK_VALUE 與繼續指令；畫面進 $tmp/err
av() {
  out=$(lib "$AV; $tty0"'; ask_value --flag --dir --value "" "$@" "要寫到哪個目錄？"; printf "%s|" "$ASK_VALUE"; print_resume 2>&1' "${@:2}" 2>"$tmp/err" <<<"$1"); rc=$?
}
av $'/srv/b'
expect "終端機輸入：ASK_VALUE 與補登" "/srv/b|→ ${SK##*/} probe --dir /srv/b" "$out"
contains "終端機輸入：問句走 stderr" "$(cat "$tmp/err")" "要寫到哪個目錄？"
av $'\n' --default /srv/d
expect "Enter 採用預設輸入，也照樣補登" "/srv/d|→ ${SK##*/} probe --dir /srv/d" "$out"
contains "畫面顯示預設輸入" "$(cat "$tmp/err")" "[/srv/d]"
av $'\n/srv/c'
expect "沒預設時 Enter 重問" "/srv/c|→ ${SK##*/} probe --dir /srv/c" "$out"
av $'/nope\n'"$tmp" --check need_dir
expect "檢查不合格重問，合格才採用" "$tmp|→ ${SK##*/} probe --dir $tmp" "$out"
contains "重問前印檢查函式的理由" "$(cat "$tmp/err")" "目錄不存在：/nope"
av 'q'
expect "q 是普通值，不是取消" "q|→ ${SK##*/} probe --dir q" "$out"
out=$(lib "$AV; $tty0"'; resume_arg --pick alpha; ask_value --flag --dir --value "" "要寫到哪個目錄？"; echo 不該到這' 2>&1 </dev/null); rc=$?
expect "EOF：結束碼 1" 1 "$rc"
contains "EOF：說已取消" "$out" "已取消"
contains "EOF：印繼續指令（含已補登的值）" "$out" "→ ${SK##*/} probe --pick alpha"
case "$out" in *不該到這*) verdict ng "EOF 之後還往下跑" ;; *) verdict ok "EOF 之後不往下跑" ;; esac

echo "[LIB v14] PR-OPS-61、76、82、83、85：bash 逐行提權由子命令呼叫"
# 假 sudo：記下每次收到的參數（一行一次），結束碼取 SUDO_RC（預設 0）；前綴參數之後的指令照跑。
mkdir -p "$tmp/bin"
cat >"$tmp/bin/sudo" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$SUDO_LOG"
[ "${SUDO_RC:-0}" = 0 ] || exit "$SUDO_RC"
while [ $# -gt 0 ]; do
  case "$1" in -n | -v) shift ;; --) shift; break ;; *) break ;; esac
done
[ $# -gt 0 ] && exec "$@"
exit 0
SH
chmod +x "$tmp/bin/sudo"
export SUDO_LOG="$tmp/sudo-log"
printf '#/   probe   x\n#/   plain   [提權] y\n' >"$tmp/table-el"
EL='SELF=$1; f=$2; cmd_probe() { require_elevation; touch "$f"; }; cmd_plain() { touch "$f"; }; _is_root() { return 1; }'
# sl <片段> [stdin 檔]：以假 sudo、無 SUDO_USER 跑片段；輸出進 $out、結束碼進 $rc
sl() {
  rm -f "$tmp/flag" "$SUDO_LOG"
  out=$(PATH="$tmp/bin:$PATH" SUDO_USER='' lib "$1" "$tmp/table-el" "$tmp/flag" 2>&1 <"${2:-/dev/null}"); rc=$?
}
log() { cat "$SUDO_LOG" 2>/dev/null; }

sl "$EL; $tty0; run_command probe"
expect "非 root＋終端機：先跑 sudo -v" "-v" "$(log)"
expect "非 root＋終端機：結束碼 0" 0 "$rc"
[ -e "$tmp/flag" ] && verdict ok "非 root＋終端機：取得憑證後進子命令" || verdict ng "非 root＋終端機：子命令沒執行"
sl "$EL; run_command probe"
expect "非 root＋無終端機：跑 sudo -n true" "-n true" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "非 root＋無終端機：免密碼可得就進子命令" || verdict ng "非 root＋無終端機：子命令沒執行"
SUDO_RC=1 sl "$EL; run_command probe a 'b c'"
expect "無終端機拿不到憑證：結束碼 2" 2 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "無終端機拿不到憑證：不執行任何步驟" || verdict ng "無終端機拿不到憑證：步驟被執行了"
contains "修法點名 NOPASSWD" "$out" "NOPASSWD"
contains "修法給不帶 sudo 的等價指令（%q 引號）" "$out" "→ ${SK##*/} probe a b\ c"
for c in probe plain; do
  rm -f "$tmp/flag" "$SUDO_LOG"
  out=$(PATH="$tmp/bin:$PATH" SUDO_USER=alice lib "$EL; _is_root() { return 0; }; run_command $c x" "$tmp/table-el" "$tmp/flag" 2>&1 </dev/null); rc=$?
  expect "以 sudo 跑整支（$c）：結束碼 2" 2 "$rc"
  [ ! -e "$tmp/flag" ] && verdict ok "以 sudo 跑整支（$c）：不執行" || verdict ng "以 sudo 跑整支（$c）：被執行了"
  contains "以 sudo 跑整支（$c）：印不帶 sudo 的指令" "$out" "→ ${SK##*/} $c x"
done
rm -f "$tmp/flag" "$SUDO_LOG"
out=$(PATH="$tmp/bin:$PATH" SUDO_USER=alice lib "$EL; _is_root() { return 0; }; $tty0; run_menu" "$tmp/table-el" "$tmp/flag" 2>&1 <<<1); rc=$?
expect "以 sudo 開選單選子命令：結束碼 2" 2 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "以 sudo 開選單：不執行" || verdict ng "以 sudo 開選單：被執行了"
out=$(SUDO_USER=alice SKELETON_LIB='' bash "$SK" --help 2>&1 </dev/null); rc=$?
expect "以 sudo 跑 --help 照常 0" 0 "$rc"
SUDO_RC=1 sl "$EL; $tty0; run_command probe"
expect "終端機 sudo -v 失敗：結束碼 1" 1 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "終端機 sudo -v 失敗：不執行任何步驟" || verdict ng "終端機 sudo -v 失敗：步驟被執行了"
SUDO_RC=1 sl "$EL; run_command probe --dry-run"
expect "--dry-run 不豁免：拿不到憑證仍結束碼 2" 2 "$rc"
case "$out" in *"+ "*) verdict ng "--dry-run 被擋時不該印預覽指令" ;; *) verdict ok "--dry-run 被擋時不印預覽" ;; esac
printf '1\n' >"$tmp/in1"
sl "$EL; $tty0; run_menu" "$tmp/in1"
expect "選單進入也先取得憑證" "-v" "$(log)"
sl "$EL; run_command plain"
expect "掛提權標籤但沒呼叫 require_elevation：不呼叫 sudo" "" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "沒呼叫 require_elevation：照常執行" || verdict ng "沒呼叫 require_elevation：被擋了"
sl "$EL; _is_root() { return 0; }; run_command probe"
expect "真正的 root 呼叫 require_elevation：不呼叫 sudo" "" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "真正的 root 呼叫 require_elevation：照常執行" || verdict ng "真正的 root 被擋了"
printf '#/   both   [刪資料] z\n' >"$tmp/table-el2"
rm -f "$tmp/flag" "$SUDO_LOG"
out=$(PATH="$tmp/bin:$PATH" SUDO_USER='' SUDO_RC=1 lib "SELF=\$1; f=\$2; cmd_both() { require_elevation; confirm_change 確定; touch \"\$f\"; }; _is_root() { return 1; }; $tty0; run_command both" "$tmp/table-el2" "$tmp/flag" 2>&1 <<<y); rc=$?
case "$out" in *"[y/N]"*) verdict ng "提權失敗時不該先問確認" ;; *) verdict ok "提權先於確認，不提問" ;; esac
HELLO_DIR="$tmp/el-hello" SUDO_USER='' lib '_is_root() { return 1; }; run_command hello --pick alpha --dry-run' >/dev/null 2>&1 </dev/null
expect "非 root：hello --dry-run 照舊 0" 0 $?
expect "預設 _is_root 讀 EUID" "1" "$(grep -c '^_is_root() { ((EUID == 0)); }$' "$SK")"

echo "[LIB v14] PR-OPS-84：as_root 只把那一行交給 sudo"
printf '#/   probe   [覆寫 提權] x\n' >"$tmp/table-ar"
AR='SELF=$1; f=$2; _is_root() { return 1; }; cmd_probe() { require_elevation; as_root "${DRY:-0}" touch "$f"; }'
ar() {  # ar <片段> [stdin]：同 sl，但用 table-ar
  rm -f "$tmp/flag" "$SUDO_LOG"
  out=$(PATH="$tmp/bin:$PATH" SUDO_USER='' lib "$1" "$tmp/table-ar" "$tmp/flag" 2>&1 <"${2:-/dev/null}"); rc=$?
}
ar "$AR; $tty0; run_command probe"
expect "終端機：sudo 收到 -v 再收到指令" "$(printf -- '-v\ntouch %s' "$tmp/flag")" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "終端機：as_root 執行了指令" || verdict ng "終端機：as_root 沒執行"
contains "印出的指令帶 sudo" "$out" "+ sudo touch $tmp/flag"
ar "$AR; run_command probe"
expect "無終端機：sudo 收到 -n 與指令" "$(printf -- '-n true\n-n touch %s' "$tmp/flag")" "$(log)"
ar "$AR; DRY=1; run_command probe"
expect "--dry-run：只取憑證、不跑指令" "-n true" "$(log)"
[ ! -e "$tmp/flag" ] && verdict ok "--dry-run：as_root 不執行" || verdict ng "--dry-run：as_root 竟執行了"
contains "--dry-run：印出實際會跑的 sudo 指令" "$out" "+ sudo -n touch $tmp/flag"
ar "$AR; _is_root() { return 0; }; run_command probe"
expect "真正的 root：不呼叫 sudo" "" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "真正的 root：as_root 直接執行" || verdict ng "真正的 root：as_root 沒執行"
contains "真正的 root：印出的指令不帶 sudo" "$out" "+ touch $tmp/flag"

echo "[結構 v14] ops-lib 區段與 manage.sh 逐字相同；標籤不再驅動行為"
blk() { sed -n '/^# ---- BEGIN ops-lib/,/^# ---- END ops-lib/p' "$1"; }
expect "manage.sh 區段等於骨架" "$(blk "$SK")" "$(blk "$PWD/scripts/manage.sh")"
for f in "$SK" "$PWD/scripts/manage.sh"; do
  expect "${f##*/} 沒有詞彙表與標籤閘" "" "$(grep -nE 'confirm_tags|TAG_VOCAB|TAG_CONSEQ|TAGS_CONFIRMED|has_tag' "$f")"
done

echo "[文件] 版號與維運說明"
! grep -q 'nameref\|local -n\|declare -n' "$SK" && verdict ok "骨架未用 nameref（bash 4.3 說明為條件式）" || verdict ng "骨架用了 nameref，需確認 bash 4.3 說明"
SM="$(dirname "$SK")/SKILL.md"
contains "SKILL.md 標明 v16" "$(cat "$SM")" "ops-lib v16"
# 同步副本要連區段外的分派器一起換；只換區段，腳本會呼叫到舊形或不存在的函式
contains "SKILL.md：同步副本連分派器一起換" "$(cat "$SM")" "Syncing a copy"
contains "SKILL.md：分派器範圍點名 refuse_sudo_run" "$(cat "$SM")" "refuse_sudo_run"
contains "SKILL.md：分派器範圍點名 Invoke-OpsMenu" "$(cat "$SM")" "Invoke-OpsMenu"
# 位元組上限（不計 \r，Windows 的 CRLF checkout 不影響）：行數上限擋不住超長行，文件就是這樣長肥的
n=$(tr -d '\r' <"$SM" | wc -c); [ "$n" -le 12000 ] && verdict ok "SKILL.md 不超過 12000 位元組" || verdict ng "SKILL.md $n 位元組，超過 12000"
n=$(tr -d '\r' <"$(dirname "$SK")/POWERSHELL.md" | wc -c); [ "$n" -le 7000 ] && verdict ok "POWERSHELL.md 不超過 7000 位元組" || verdict ng "POWERSHELL.md $n 位元組，超過 7000"
doc=$(cat "$SM" "$(dirname "$SK")"/*.md 2>/dev/null)
contains "SKILL.md：每個步驟都必須可重跑" "$doc" "Every step must be rerunnable"
sm=$(cat "$SM")
contains "SKILL.md：提問先講原因再問" "$sm" "Reason first, then the ask"
contains "SKILL.md：提問範例表" "$sm" "以上 3 個目錄是上次匯出的暫存，刪了無法復原。刪除？[y/N]"
contains "SKILL.md：在用到答案的步驟裡問" "$sm" "Put the prompt inside the step that consumes it"
contains "SKILL.md：自由值走 ask_value" "$sm" "every free value through \`ask_value\`"
contains "SKILL.md：ask_value 不可問機密" "$sm" "a secret never goes through \`ask_value\`"
contains "SKILL.md：顏色只有三種意思（PR-OPS-100）" "$sm" "Colour carries three meanings and nothing else"
contains "SKILL.md：用一般色不用亮色" "$sm" "Use the normal colours, never the bright ones"
contains "SKILL.md：顏色看 stderr" "$sm" "Colour turns off when stderr is not a terminal"
contains "SKILL.md：每行最多兩個標籤（PR-OPS-47）" "$sm" "at most two per row"
contains "SKILL.md：拆不開時提權最先讓位（PR-OPS-47）" "$sm" "\`提權\` yields first"
contains "POWERSHELL.md：亮色是刻意與 bash 不同" "$(cat "$(dirname "$SK")/POWERSHELL.md")" 'Do not "fix" one side to match the other'
contains "SKILL.md：耗時步驟先查狀態再 skip" "$doc" "calls \`skip\` when the work is already done"
contains "SKILL.md：說明 1–3 行" "$doc" "1–3 lines"
contains "SKILL.md：說明回答改什麼" "$doc" "what it changes"
contains "SKILL.md：說明回答重跑會怎樣" "$doc" "what a rerun does"
contains "SKILL.md：說明回答停在這裡的狀態" "$doc" "what state the system is in"
contains "SKILL.md：resume_arg 用法" "$doc" "resume_arg --pick alpha,gamma"
contains "SKILL.md：不自動加 -y" "$doc" "never with \`-y\` added"
contains "維護規則：兩個版號即有一支沒同步" "$doc" "two different version numbers"
contains "陷阱：read 讀到輸入結尾" "$doc" "read -r x ||"
contains "SKILL.md：提權逐行經 as_root" "$doc" 'goes through `as_root "$dry" <command>...`'
contains "SKILL.md：以 sudo 跑整支一律拒絕" "$doc" 'root with `SUDO_USER` set) exits `2` for every subcommand'
contains "SKILL.md：預設勾選只是起始畫面" "$doc" 'Checked rows are only the starting screen'
contains "SKILL.md：提權由子命令第一行呼叫" "$doc" 'calls `require_elevation` as its first line'
contains "POWERSHELL.md：--checked 對應 -Checked" "$doc" '`Select-OpsMulti`, `-Checked`'
contains "POWERSHELL.md：整個行程為管理員是刻意的" "$doc" 'This whole-process check is deliberate where bash elevates per command'
contains "陷阱：grep -q 與 pipefail" "$doc" "SIGPIPE"
contains "陷阱：-u 下的空陣列" "$doc" '${arr[@]}'
contains "陷阱：local x=\$(cmd)" "$doc" 'local x=$(cmd)'
contains "bash 4.3 條目" "$doc" "bash 4.3"
contains "陷阱：空白拼接的成員檢查" "$doc" 'case " $list " in *" $x "*'
contains "挑選旗標收名稱、走 pick_by_name" "$doc" "pick_by_name"
contains "單選走 select_one" "$doc" "select_one"
contains "單選的無人值守走 pick_one_by_name" "$doc" "pick_one_by_name"
contains "ops-lib 放法：離不開 repo 才可 source 共用檔" "$doc" "scripts/lib/ops-lib.sh"
contains "驗證：shellcheck 未安裝時的 uvx 備援" "$doc" "uvx --from shellcheck-py shellcheck"

echo
if [ $fail -eq 0 ]; then echo "ops-script 骨架測試全部通過。"; else echo "ops-script 骨架測試未通過。"; fi
exit $fail
