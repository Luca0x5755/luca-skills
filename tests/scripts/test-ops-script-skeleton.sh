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
b=$(grep -n '^# ---- BEGIN ops-lib v13 ----$' "$SK" | cut -d: -f1)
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
case "$out" in *"$esc["*) verdict ng "stdout 非終端機應關閉色碼" ;; *) verdict ok "stdout 非終端機關閉色碼" ;; esac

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
out=$(bash "$SK" hello </dev/null 2>&1); expect "hello 無 --pick 且無終端機回 2" 2 $?
contains "hello 無終端機時點名 --pick" "$out" "改用 --pick"
bash "$SK" hello --pick delta </dev/null >/dev/null 2>&1; expect "--pick 不認得的名稱回 2" 2 $?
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
out=$(HELLO_DIR="$d5" lib "_is_tty() { return 0; }; run_command hello --step" 2>&1 >/dev/null <<<$'\nq\n'); rc=$?
contains "已存在的 gamma 畫成 [x]" "$out" "3) [x] gamma"
contains "不存在的 alpha 畫成 [ ]" "$out" "1) [ ] alpha"
contains "直接 Enter 選定預設，繼續指令帶 --pick gamma" "$out" "→ skeleton.sh hello --step --pick gamma"

echo "[回歸 v2] 審查發現的缺陷"
# 輸入行不得依目前目錄的檔名做 glob 展開
mkdir -p "$tmp/globdir" && : >"$tmp/globdir/2" && : >"$tmp/globdir/a"
out=$(cd "$tmp/globdir" && SKELETON_LIB=1 bash -c 'source "$1"; multiselect T a b c' _ "$SK" 2>/dev/null <<<$'*\n\n' | paste -sd, -)
expect "輸入 * 不會被展開成檔名" "" "$out"
# 巨大範圍夾進 1..n，結果正確（不靠跑完迴圈）
ms $'1-999999\n\n' 3; expect "範圍 1-999999 只切換 1..3" "1,2,3" "$MS_OUT"
# --pick 的空值不得靜默成功
bash "$SK" hello --pick , >/dev/null 2>&1 </dev/null; expect "--pick , 回 2" 2 $?
bash "$SK" hello --pick "" >/dev/null 2>&1 </dev/null; expect "--pick 空字串回 2" 2 $?
out=$(bash "$SK" hello --pick "" 2>&1 </dev/null); contains "--pick 空字串訊息指向 --pick" "$out" "--pick"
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
  bash "$SK" hello --pick "$v" >/dev/null 2>&1 </dev/null; expect "CLI --pick「${v//$'\n'/\\n}」回 2" 2 $?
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
out=$(HELLO_DIR="$d11" lib "$tty0; main --step" 2>&1 <<<$'1\n1\n\n'); rc=$?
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
out=$(HELLO_DIR="$tmp/r-step2" lib "$tty0; run_command hello --step" 2>&1 >/dev/null <<<$'1 3\n\nq\n')
contains "逐步模式 q 也補登 --pick" "$out" "→ skeleton.sh hello --step --pick alpha,gamma"
cmdline=$(sed -n 's/^→ skeleton\.sh hello //p' <<<"$out")
# shellcheck disable=SC2086
HELLO_DIR="$d12" lib "$tty0; run_command hello $cmdline" >/dev/null 2>&1 <<<$'\n'; expect "逐步模式的繼續指令照樣重跑回 0" 0 $?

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
printf '#/   a   [連網 刪資料 提權 停機] x\n#/   b   y\n' >"$tmp/table-order"
out=$(menu_rows 'SELF=$1' "$tmp/table-order")
contains "多個標籤依詞彙表順序，後果在前" "$out" "[停機 刪資料 提權 連網] x"
check_menu_lines "$out"

echo "[LIB] PR-OPS-46：標籤不在詞彙表"
printf '#/   a   [需確認] x\n' >"$tmp/table-bad"
lib 'SELF=$1; run_menu' "$tmp/table-bad" </dev/null >"$tmp/bad.out" 2>&1; expect "畫選單遇表外詞結束碼 1" 1 $?
contains "選單訊息點名那個詞" "$(cat "$tmp/bad.out")" "需確認"
contains "選單訊息點名子命令" "$(cat "$tmp/bad.out")" "子命令 a"
out=$(lib 'SELF=$1; cmd_a() { echo RAN; }; run_command a' "$tmp/table-bad" 2>&1 </dev/null); rc=$?
expect "執行表外詞的子命令結束碼 1" 1 "$rc"
contains "執行時訊息點名那個詞" "$out" "需確認"
case "$out" in *RAN*) verdict ng "表外詞的子命令不該執行" ;; *) verdict ok "表外詞的子命令不執行" ;; esac

echo "[LIB] PR-OPS-26～28：confirm_tags"
printf '#/   probe   [停機 刪資料] x\n#/   two   [提權] y\n' >"$tmp/table-ct"
CT='_is_root() { return 0; }; SELF=$1; cmd_probe() { confirm_tags "確定？" && echo PASSED; }; cmd_two() { confirm_tags "確定？" && echo PASSED; }'
out=$(lib "$CT; YES=1; run_command probe" "$tmp/table-ct" 2>&1 </dev/null); rc=$?
expect "-y 時 confirm_tags 通過" 0 "$rc"
contains "-y 時印 PASSED" "$out" "PASSED"
case "$out" in *"[y/N]"*) verdict ng "-y 時不該提問" ;; *) verdict ok "-y 時不提問" ;; esac
out=$(lib "$CT; run_command probe" "$tmp/table-ct" 2>&1 </dev/null); rc=$?
expect "沒有 -y 沒有終端機結束碼 2" 2 "$rc"
contains "訊息點名 -y" "$out" "-y"
out=$(lib "$CT; $tty0; run_command probe" "$tmp/table-ct" 2>&1 <<<y); rc=$?
contains "提示以「這會…。」開頭接作者提示" "$out" "這會停機、刪資料。確定？ [y/N]"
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
out=$(lib "$CT; $tty0; run_command two" "$tmp/table-ct" 2>&1 <<<y)
contains "只有前提標籤時提示不加「這會」" "$out" "確定？ [y/N]"
case "$out" in *"這會"*) verdict ng "前提標籤不該產生「這會」" ;; *) verdict ok "前提標籤不產生「這會」" ;; esac

echo "[LIB] PR-OPS-29～32：run 的未確認防護"
printf '#/   probe   [覆寫] x\n#/   plain   [提權] y\n#/   bare   z\n' >"$tmp/table-run"
RN='_is_root() { return 0; }; SELF=$1; f=$2; cmd_probe() { "$@"; run 0 touch "$f"; }; cmd_plain() { run 0 touch "$f"; }; cmd_bare() { run 0 touch "$f"; }'
mk() { rm -f "$tmp/flag"; }
mk; out=$(lib "$RN; cmd_probe() { run 0 touch \"\$f\"; }; run_command probe" "$tmp/table-run" "$tmp/flag" 2>&1 </dev/null); rc=$?
expect "未確認就 run：結束碼 1" 1 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "未確認就 run：指令不執行" || verdict ng "未確認就 run：指令被執行了"
contains "訊息點名子命令名" "$out" "probe"
contains "訊息點名 confirm_tags" "$out" "confirm_tags"
mk; lib "$RN; cmd_probe() { confirm_tags 確定 || true; run 0 touch \"\$f\"; }; $tty0; run_command probe" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 <<<n; rc=$?
expect "確認答 No 後 run 仍擋：結束碼 1" 1 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "確認答 No 後 run 仍擋" || verdict ng "確認答 No 後指令仍被執行"
mk; lib "$RN; cmd_probe() { confirm 確定; run 0 touch \"\$f\"; }; $tty0; run_command probe" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 <<<y; rc=$?
expect "單純 confirm 不解鎖 run：結束碼 1" 1 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "單純 confirm 不解鎖 run" || verdict ng "單純 confirm 竟解鎖了 run"
mk; lib "$RN; cmd_probe() { confirm_tags 確定; run 0 touch \"\$f\"; }; YES=1; run_command probe" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 </dev/null; rc=$?
expect "-y 通過 confirm_tags 後 run 執行" 0 "$rc"
[ -e "$tmp/flag" ] && verdict ok "通過後指令真的執行" || verdict ng "通過後指令沒執行"
mk; lib "$RN; cmd_probe() { confirm_tags 確定; run 0 touch \"\$f\"; }; $tty0; run_command probe" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 <<<y; rc=$?
[ -e "$tmp/flag" ] && verdict ok "答 y 通過後指令執行" || verdict ng "答 y 通過後指令沒執行"
mk; out=$(lib "$RN; cmd_probe() { run 1 touch \"\$f\"; }; run_command probe" "$tmp/table-run" "$tmp/flag" 2>/dev/null </dev/null); rc=$?
expect "--dry-run 的 run 不因未確認而拒絕" 0 "$rc"
expect "--dry-run 只印指令" "+ touch $tmp/flag" "$out"
[ ! -e "$tmp/flag" ] && verdict ok "--dry-run 不執行" || verdict ng "--dry-run 竟執行了"
mk; lib "$RN; run_command plain" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 </dev/null
[ -e "$tmp/flag" ] && verdict ok "只掛前提標籤的子命令 run 不要求確認" || verdict ng "前提標籤的子命令被擋"
mk; lib "$RN; run_command bare" "$tmp/table-run" "$tmp/flag" >/dev/null 2>&1 </dev/null
[ -e "$tmp/flag" ] && verdict ok "無標籤的子命令 run 照舊" || verdict ng "無標籤的子命令被擋"

echo "[CLI+LIB] PR-OPS-37：clean"
cd_="$tmp/clean-d"; rm -rf "$cd_"; mkdir -p "$cd_/alpha" "$cd_/gamma"
out=$(HELLO_DIR="$cd_" lib "$tty0; run_command clean" 2>&1 <<<n); rc=$?
expect "終端機答 n：結束碼 1" 1 "$rc"
contains "提示以「這會刪資料。」開頭" "$out" "這會刪資料。"
before=${out%%這會刪資料。*}
contains "目錄清單在提示之前" "$before" "$cd_/alpha"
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

echo "[LIB v11] PR-OPS-33、60～65：bash 逐行提權"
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
printf '#/   probe   [提權] x\n#/   plain   y\n' >"$tmp/table-el"
EL='SELF=$1; f=$2; cmd_probe() { touch "$f"; }; cmd_plain() { touch "$f"; }; _is_root() { return 1; }'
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
expect "沒掛提權：不呼叫 sudo" "" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "沒掛提權：照常執行" || verdict ng "沒掛提權：被擋了"
sl "$EL; _is_root() { return 0; }; run_command probe"
expect "真正的 root 掛提權：不呼叫 sudo" "" "$(log)"
[ -e "$tmp/flag" ] && verdict ok "真正的 root 掛提權：照常執行" || verdict ng "真正的 root 被擋了"
printf '#/   both   [刪資料 提權] z\n' >"$tmp/table-el2"
rm -f "$tmp/flag" "$SUDO_LOG"
out=$(PATH="$tmp/bin:$PATH" SUDO_USER='' SUDO_RC=1 lib "SELF=\$1; f=\$2; cmd_both() { confirm_tags 確定; touch \"\$f\"; }; _is_root() { return 1; }; $tty0; run_command both" "$tmp/table-el2" "$tmp/flag" 2>&1 <<<y); rc=$?
case "$out" in *"[y/N]"*) verdict ng "提權失敗時不該先問確認" ;; *) verdict ok "提權先於確認，不提問" ;; esac
HELLO_DIR="$tmp/el-hello" SUDO_USER='' lib '_is_root() { return 1; }; run_command hello --pick alpha --dry-run' >/dev/null 2>&1 </dev/null
expect "非 root：hello --dry-run 照舊 0" 0 $?
expect "預設 _is_root 讀 EUID" "1" "$(grep -c '^_is_root() { ((EUID == 0)); }$' "$SK")"

echo "[LIB v11] PR-OPS-63：as_root 只把那一行交給 sudo"
printf '#/   probe   [提權] x\n#/   guard   [覆寫 提權] y\n' >"$tmp/table-ar"
AR='SELF=$1; f=$2; _is_root() { return 1; }; cmd_probe() { as_root "${DRY:-0}" touch "$f"; }; cmd_guard() { as_root 0 touch "$f"; }'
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
ar "$AR; run_command guard"
expect "後果標籤未確認：as_root 也擋，結束碼 1" 1 "$rc"
[ ! -e "$tmp/flag" ] && verdict ok "後果標籤未確認：as_root 不執行" || verdict ng "後果標籤未確認：as_root 竟執行了"

echo "[結構 v13] ops-lib 區段與 manage.sh 逐字相同"
blk() { sed -n '/^# ---- BEGIN ops-lib/,/^# ---- END ops-lib/p' "$1"; }
expect "manage.sh 區段等於骨架" "$(blk "$SK")" "$(blk "$PWD/scripts/manage.sh")"

echo "[文件] 版號與維運說明"
! grep -q 'nameref\|local -n\|declare -n' "$SK" && verdict ok "骨架未用 nameref（bash 4.3 說明為條件式）" || verdict ng "骨架用了 nameref，需確認 bash 4.3 說明"
SM="$(dirname "$SK")/SKILL.md"
contains "SKILL.md 標明 v13" "$(cat "$SM")" "ops-lib v13"
doc=$(cat "$SM" "$(dirname "$SK")"/*.md 2>/dev/null)
contains "SKILL.md：每個步驟都必須可重跑" "$doc" "Every step must be rerunnable"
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
contains "SKILL.md：v11 同步要帶區段外的分派器" "$doc" 'Syncing a bash script to v11 also copies the dispatcher functions'
contains "SKILL.md：v12 同步要帶選單排版" "$doc" 'Syncing to v12 also copies `menu_items` and `menu_row`'
contains "SKILL.md：預設勾選只是起始畫面" "$doc" 'Checked rows are only the starting screen'
contains "SKILL.md：v13 同步改多選器提示列" "$doc" 'Syncing to v13 changes the `multiselect` prompt line'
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
