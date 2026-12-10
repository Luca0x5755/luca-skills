#!/usr/bin/env bash
#/ 用法：manage.sh [子命令] [代理...] [選項]
#/
#/ 把本 repo 的技能連進代理的技能目錄。
#/ 也能移除或檢查這些連結。
#/ 不帶參數執行時，先選動作，再選代理。
#/ 給排程或其他腳本呼叫時，請寫明子命令與代理。
#/
#/ 子命令：
#/   install     把技能連進代理目錄
#/   uninstall   移除本 repo 建的連結
#/   status      唯讀檢查連結狀態
#/
#/ install：會一併移除失效的舊連結。
#/   --dry-run    只列出要做的事，不實際執行
#/ uninstall：只移除本 repo 建的連結。其他技能不會動。
#/   --dry-run    只列出要移除的連結，不實際移除
#/   -y, --yes    已無作用，保留給舊的呼叫方式
#/ status：發現任何問題，結束碼是 1。
#/
#/ 代理：claude、copilot、codex。
#/ 可以一次給多個代理。
#/ 沒給代理時，會在終端機上詢問。
#/ 沒有終端機又沒給代理，結束碼是 2。
#/ 只給代理名稱，等於 install。例：bash scripts/manage.sh claude
#/
#/ 選項：
#/   -h, --help   顯示這份說明
#/
#/ 結束碼：0 完成、1 失敗或操作者取消、2 用法錯誤
#
# 只處理「本 repo 建立」的連結（目標落在本 repo 的 core/ 或 draft/ 底下，斷鏈也算）；外來的同名技能一律不碰。
#   - 子命令表就是上方的 `#/` 行：--help 逐字印出它們，選單與分派解析同一批行。
#     子命令列固定「#/」加三個空格縮排；名稱 x-y 分派到函式 cmd_x_y。
#   - ops-lib 區段逐字複製、不准手改；要改就改 skills/draft/ops-script/skeleton.sh 並升版號。
#   - 測試接縫：MANAGE_LIB=1，只定義函式、不跑主流程。

# 拒絕被 source：set -e 與 exit 會汙染操作者的 shell。要載入請用測試接縫。
# 守衛放在 set 之前，被擋時呼叫端的 shell 選項不會被動到。
if [[ "${BASH_SOURCE[0]}" != "$0" && "${MANAGE_LIB:-}" != "1" ]]; then
  printf '✗ 不可 source 這支腳本\n    請直接執行；要在測試中載入函式，設定 MANAGE_LIB=1\n' >&2
  return 1
fi

# 嚴格模式只是安全網：重要的失敗一律自己攔下、用 die 回報，不靠 set -e 報錯。
set -euo pipefail

# ---- BEGIN ops-lib v16 ----
# 終端機探針：全區段唯一碰 -t 的地方，測試覆寫它來模擬終端機。
_is_tty() { [[ -t "$1" ]]; }

# 顏色：stderr 非終端機、NO_COLOR 非空、TERM=dumb 任一成立即關閉。可重複呼叫。
# 看 stderr 不看 stdout：上色的畫面全走 stderr，`2> log` 才不會把色碼寫進檔案。
# 顏色只有三種意思：紅黃綠是結果、青色 ? 是在等操作者、粗體是段落。用一般色不用亮色：亮黃、亮綠在淺色主題看不清。
color_init() {
  if _is_tty 2 && [[ -z "${NO_COLOR:-}" && "${TERM:-}" != "dumb" ]]; then
    RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; CYAN=$'\033[36m'
    BOLD=$'\033[1m'; RESET=$'\033[0m'
  else
    RED=""; GREEN=""; YELLOW=""; CYAN=""; BOLD=""; RESET=""
  fi
  # 等待記號：每個讀輸入的行以它開頭。無色時照樣印 ?，意思不只靠顏色。
  ASK_MARK="$CYAN?$RESET "
}
color_init

# die_with CODE 標題 [怎麼修...]：先寫錯什麼、再寫怎麼修，全走 stderr。
die_with() {
  local code=$1 title=${2:-發生錯誤} line
  shift $(($# < 2 ? $# : 2))
  printf '%s✗ %s%s\n' "$RED$BOLD" "$title" "$RESET" >&2
  for line in "$@"; do printf '    %s\n' "$line" >&2; done
  exit "$code"
}
die() { die_with 1 "$@"; }

# confirm 提示：預設 No；只有 y／yes（不分大小寫）回 0，EOF 也是 No。
confirm() {
  local ans=""
  printf '%s%s [y/N] ' "$ASK_MARK" "$1" >&2
  read -r ans || true
  case "$ans" in [yY] | [yY][eE][sS]) return 0 ;; *) return 1 ;; esac
}

# confirm_change 提示：改動系統前的確認，提示由呼叫端寫明會改什麼。-y（YES=1）不問就過；
# 沒有 -y 又沒終端機 exit 2；終端機上預設 No。呼叫前先列出受影響的對象，操作者才答得出來。
confirm_change() {
  if ((${YES:-0})); then return 0; fi
  _is_tty 0 || die_with 2 "需要確認" "沒有終端機，無法詢問；確定要做就加 -y"
  confirm "$1"
}

# require_tty [怎麼修...]：只看 stdin。缺值要詢問的路徑先過這關，沒有終端機就 exit 2。
# 修法由呼叫端給（點名該補的選項）；不給才用通用句。
require_tty() {
  (($#)) || set -- "改用選項或參數傳入所需的值，或在終端機中執行"
  _is_tty 0 || die_with 2 "需要終端機" "$@"
}

# ---- 結果回報 ----
# 計數與訊息：每個行程從 0 開始。計數一律用 $((…))，不用 ((n++))（n 為 0 時回傳 1，set -e 會中止）。
N_PASS=0; N_FAIL=0; N_WARN=0; N_SKIP=0
ISSUES=()

# ---- 繼續指令 ----
# RESUME_CMD 子命令名、RESUME_ARGS 原參數（皆由 run_command 在區段外記下），之後接 resume_arg 補登的值。
# 沒記下子命令（例如不走這種 run_command 的腳本）就不印，所以 -u 下也安全。
RESUME_CMD=""; RESUME_ARGS=()

# resume_arg 參數...：子命令在互動中問來一個值，就補登它的等價參數（例：resume_arg --pick alpha,gamma）。
# 補了，重跑才不會再問一次；沒問過的值不必補，原參數已經在了。
resume_arg() { RESUME_ARGS+=("$@"); }

# print_resume：沒做完就停下時印一行繼續指令，走 stderr、寫法同選單的等價指令。
# 逐步模式的 q 與 finish 有 fail 共用它；從不自動加 -y，互動按過的確認重跑時要再確認一次。
# 單純字元原樣印，其餘用 %q 保住含空白的參數。
print_resume() {
  local w line
  [[ -n "$RESUME_CMD" ]] || return 0
  line="→ ${SCRIPT_NAME:-${0##*/}} $RESUME_CMD"
  for w in ${RESUME_ARGS[@]+"${RESUME_ARGS[@]}"}; do
    if [[ "$w" =~ ^[A-Za-z0-9_.,:/=@%+-]+$ ]]; then line+=" $w"; else line+=" $(printf '%q' "$w")"; fi
  done
  printf '%s\n' "$line" >&2
}

# ---- 逐步模式 ----
# 全域狀態（本區段保留的名稱）：STEP_ON 開關、STEP_ALL 已按 a、STEP_N 目前步驟的流水號。
STEP_ON=0; STEP_ALL=0; STEP_N=0

# enable_step_mode：開啟逐步模式。停點讀 stdin，所以沒有終端機就 exit 2、什麼都還沒做。
# 由子命令在解析完參數後呼叫；修法點名 --step，因為操作者只能拿掉它。
enable_step_mode() {
  require_tty "拿掉 --step，或在終端機中執行"
  STEP_ON=1
}

# _step_gate 標題：停點。Enter 執行；a 執行並讓之後不再停；q 或 EOF 先印總表、點名停在哪一步之前，exit 1；
# 其他輸入（含 y）重問。沒有跳過：跳過的步驟若記成 [PASS] 就是說謊。
_step_gate() {
  local ans=""
  while true; do
    printf '%s[Enter 執行、a 之後不再停、q 離開] ' "$ASK_MARK" >&2
    # 最後一行沒有換行時 read 回非 0 但 ans 有值：有值就照常處理，只有真正的 EOF 才當 q。
    read -r ans || [[ -n "$ans" ]] || ans=q
    case "$ans" in
      "") return 0 ;;
      [aA]) STEP_ALL=1; return 0 ;;
      [qQ])
        printf '\n' >&2
        print_summary
        printf '停在步驟 %d「%s」之前\n' "$STEP_N" "$1" >&2
        print_resume
        exit 1
        ;;
    esac
  done
}

# step 標題 [說明行...]：步驟標題，走 stderr。說明行（選填，1–3 行）只在逐步模式印；
# 逐步模式下標題帶流水號並在執行前停一次（a 之後只印不停）。停點掛在 step、不掛在 run：
# 掛在 run 會讓被跳過的步驟記成 [PASS]。
step() {
  local title=$1 line
  shift
  if ((!STEP_ON)); then
    printf '%s== %s%s\n' "$BOLD" "$title" "$RESET" >&2
    return 0
  fi
  STEP_N=$((STEP_N + 1))
  printf '%s== 步驟 %d：%s%s\n' "$BOLD" "$STEP_N" "$title" "$RESET" >&2
  for line in "$@"; do printf '   %s\n' "$line" >&2; done
  if ((!STEP_ALL)); then _step_gate "$title"; fi
}

# _tagline 縮排 "[標籤] 內容"：只給標籤上色，內容維持預設色；[SKIP] 不上色。
_tagline() {
  local c=""
  case "$2" in "[PASS] "*) c=$GREEN ;; "[WARN] "*) c=$YELLOW ;; "[FAIL] "*) c=$RED ;; esac
  printf '%s%s%s%s %s\n' "$1" "$c" "${2%%] *}]" "${c:+$RESET}" "${2#*] }" >&2
}

pass() { N_PASS=$((N_PASS + 1)); _tagline "" "[PASS] $*"; }
skip() { N_SKIP=$((N_SKIP + 1)); _tagline "" "[SKIP] $*"; }
warn() {
  N_WARN=$((N_WARN + 1)); ISSUES+=("[WARN] $*")
  _tagline "" "[WARN] $*"
}
fail() {
  N_FAIL=$((N_FAIL + 1)); ISSUES+=("[FAIL] $*")
  _tagline "" "[FAIL] $*"
}

# print_summary：總表走 stderr，並重列所有 fail 與 warn。
# 空陣列在 -u 下要用 ${arr[@]+"${arr[@]}"}，舊版 bash 直接展開會當成未設定變數。
print_summary() {
  local line
  printf '總計：pass %d  fail %d  warn %d  skip %d\n' "$N_PASS" "$N_FAIL" "$N_WARN" "$N_SKIP" >&2
  for line in ${ISSUES[@]+"${ISSUES[@]}"}; do _tagline "  " "$line"; done
}

# finish：印總表後結束；有任何 fail 結束碼為 1，否則 0。
finish() {
  print_summary
  if ((N_FAIL > 0)); then print_resume; exit 1; fi
  exit 0
}

# ---- 多選器 ----
# _ms_toggle LO HI：切換 MS_SEL 的第 LO～HI 項（1 起算）；越界的部分忽略。
_ms_toggle() {
  local i lo=$1 hi=$2 t
  if ((lo > hi)); then t=$lo; lo=$hi; hi=$t; fi
  # 夾進 1..n：越界的部分直接不走，不靠迴圈跑完再丟棄。
  if ((lo < 1)); then lo=1; fi
  if ((hi > ${#MS_SEL[@]})); then hi=${#MS_SEL[@]}; fi
  for ((i = lo; i <= hi; i++)); do MS_SEL[i - 1]=$((1 - MS_SEL[i - 1])); done
}

# _ms_apply 一行輸入：a 全選、n 全不選、「3」「5-7」切換；不認得的記號忽略。
_ms_apply() {
  local tok i toks=()
  # 用 read -a 切詞：for tok in $1 會讓 * 與 ? 依目前目錄的檔名展開。
  read -ra toks <<<"$1" || true
  for tok in ${toks[@]+"${toks[@]}"}; do
    if [[ "$tok" =~ ^[aA]$ ]]; then
      for i in "${!MS_SEL[@]}"; do MS_SEL[i]=1; done
    elif [[ "$tok" =~ ^[nN]$ ]]; then
      for i in "${!MS_SEL[@]}"; do MS_SEL[i]=0; done
    elif [[ "$tok" =~ ^([0-9]{1,6})-([0-9]{1,6})$ ]]; then
      _ms_toggle "$((10#${BASH_REMATCH[1]}))" "$((10#${BASH_REMATCH[2]}))"
    elif [[ "$tok" =~ ^[0-9]{1,6}$ ]]; then
      _ms_toggle "$((10#$tok))" "$((10#$tok))"
    fi
  done
}

# _ms_check 編號...：把預設勾選寫進 MS_SEL；編號越界是呼叫端的 bug，以結束碼 1 點名它。
_ms_check() {
  local tok
  for tok in "$@"; do
    if ! [[ "$tok" =~ ^[0-9]{1,6}$ ]] || ((10#$tok < 1 || 10#$tok > ${#MS_SEL[@]})); then
      die "multiselect --checked 的編號無效：$tok" "只能給 1～${#MS_SEL[@]} 的編號"
    fi
    MS_SEL[10#$tok - 1]=1
  done
}

# multiselect [--checked "編號..."] 標題 項目...（MS_SEL 為本區段保留的全域名）：畫面與提示走 stderr；確定後 stdout 每行一個選中的編號（1 起算、遞增）、回傳 0。
# --checked：預設勾選，空白或換行分隔，與本函式的輸出同形；只是畫面的初始狀態，Enter 照目前勾選確定。
# 取消（q、什麼都沒選就 Enter，或讀到 EOF）回傳 1、stdout 無輸出；用 return，由呼叫端決定怎麼收尾。
multiselect() {
  local checked="" title line="" i n w picked=0 toks=()
  if [[ "${1-}" == "--checked" ]]; then checked=$2; shift 2; fi
  title=$1
  shift
  local items=("$@")
  n=${#items[@]}
  w=${#n}
  MS_SEL=()
  for ((i = 0; i < n; i++)); do MS_SEL+=(0); done
  read -r -d '' -a toks <<<"$checked" || true
  _ms_check ${toks[@]+"${toks[@]}"}
  while true; do
    printf '%s%s（例：1 3 5-7；a 全選、n 全不選、Enter 確定、q 取消）\n' "$ASK_MARK" "$title" >&2
    # 編號在前、標記在後，編號欄寬依項目數；與選單的 `N) 名稱` 對齊。
    for ((i = 0; i < n; i++)); do
      printf '  %*d) [%s] %s\n' "$w" "$((i + 1))" "$( ((MS_SEL[i])) && echo x || echo ' ')" "${items[i]}" >&2
    done
    printf '輸入編號：' >&2
    IFS= read -r line || return 1
    if [[ -z "${line//[[:space:]]/}" ]]; then break; fi
    if [[ "$line" =~ ^[[:space:]]*[qQ][[:space:]]*$ ]]; then return 1; fi
    _ms_apply "$line"
  done
  for ((i = 0; i < n; i++)); do
    if ((MS_SEL[i])); then printf '%d\n' "$((i + 1))"; picked=1; fi
  done
  ((picked)) || return 1
}

# ---- 單選器 ----
# select_one [--help-with 函式] 標題 項目... [說明列]：畫面與提示走 stderr；輸入有效編號即選定，stdout 印該編號（1 起算）、回傳 0。
# Enter、q 或讀到 EOF 回傳 1、stdout 無輸出；越界或看不懂的輸入說明後重問（只讀一個值，忽略它等於沒反應）。
# --help-with：最後一個參數是 0 號列的文字，由呼叫端與其他項目用同一套欄位排好；選 0 就呼叫該函式
# （輸出導到 stderr）再重畫；0 在迴圈內消化，永遠不回傳。
select_one() {
  local help_fn="" help_row="" title line="" i n w
  if [[ "${1-}" == "--help-with" ]]; then help_fn=$2; shift 2; fi
  title=$1
  shift
  if [[ -n "$help_fn" ]]; then
    help_row=${!#}
    set -- "${@:1:$#-1}"
  fi
  local items=("$@")
  n=${#items[@]}
  w=${#n}
  while true; do
    printf '%s%s（q 取消）\n' "$ASK_MARK" "$title" >&2
    for ((i = 0; i < n; i++)); do printf '  %*d) %s\n' "$w" "$((i + 1))" "${items[i]}" >&2; done
    if [[ -n "$help_fn" ]]; then printf '  %*d) %s\n' "$w" 0 "$help_row" >&2; fi
    printf '輸入編號：' >&2
    # 不設 IFS=：讓 read 去掉前後空白，「 3 」照樣選得到。
    read -r line || return 1
    case "$line" in "" | [qQ]) return 1 ;; esac
    if [[ -n "$help_fn" && "$line" =~ ^[0-9]{1,6}$ ]] && ((10#$line == 0)); then
      "$help_fn" >&2
      continue
    fi
    if [[ "$line" =~ ^[0-9]{1,6}$ ]] && ((10#$line >= 1 && 10#$line <= n)); then
      printf '%d\n' "$((10#$line))"
      return 0
    fi
    printf '無效的選項：%s\n' "$line" >&2
  done
}

# pick_by_name 旗標 值 項目...：無人值守時的挑選。值是逗號分隔的項目名稱，逐一與項目整串精確比對（分大小寫）；
# 輸出與 multiselect 相同（stdout 每行一個編號、1 起算、遞增、不重複），呼叫端兩條路共用同一段收尾。
# 收名稱不收編號：編號跟著清單順序走，清單一改，排程裡的編號就指到別的項目。
# 空值或任何一個不認得的名稱都以結束碼 2 結束，訊息列出可用的名稱。
pick_by_name() {
  local flag=$1 raw=$2 v i hit hint vals=() sel=()
  shift 2
  local items=("$@")
  hint="可用的名稱（逗號分隔）：$(IFS=,; printf '%s' "${items[*]}")"
  for i in "${!items[@]}"; do sel+=(0); done
  [[ -n "$raw" ]] || die_with 2 "$flag 沒有值" "$hint"
  # -d '' 讀到輸入結尾：值裡的換行留在欄位內、比對失敗；預設的 read 只讀第一行，會讓「alpha\n其他」蒙混過關。
  # 補一個逗號再切：read 會丟掉結尾的空欄位，補上之後「alpha,」的空名稱才留得下來、被擋。
  IFS=, read -r -d '' -a vals < <(printf '%s,' "$raw") || true
  for v in "${vals[@]}"; do
    hit=0
    for i in "${!items[@]}"; do
      if [[ "$v" == "${items[i]}" ]]; then sel[i]=1; hit=1; fi
    done
    ((hit)) || die_with 2 "$flag 的值無效：${v:-（空）}" "$hint"
  done
  for i in "${!items[@]}"; do
    if ((sel[i])); then printf '%d\n' "$((i + 1))"; fi
  done
}

# pick_one_by_name 旗標 值 項目...：pick_by_name 的單選版，select_one 的無人值守路徑；給了不只一個名稱就以結束碼 2 結束。
pick_one_by_name() {
  local flag=$1 picks
  picks=$(pick_by_name "$@") || exit "$?"
  [[ "$picks" != *$'\n'* ]] || die_with 2 "$flag 只能選一個：$2" "只給一個名稱，不要用逗號列出多個"
  printf '%s\n' "$picks"
}

# ---- 輸入 ----
# ask_value --flag 旗標 --value 值 [--default 預設輸入] [--check 函式] 問句：自由值（如路徑）的唯一入口，結果寫進 ASK_VALUE。
# 旗標有值：只跑檢查，不合格 exit 2、合格就採用，不提問也不補登（原參數已記下）。
# 旗標沒值：沒有終端機 exit 2、點名旗標（預設輸入不在無人值守時採用）；有終端機就提問——
#   Enter 有預設輸入就採用、沒有就重問；檢查不合格印理由後重問；EOF 印繼續指令、exit 1；沒有取消字，q 是普通值。
#   成功就 resume_arg 旗標 值，繼續指令重跑時不再問。
# 不用 stdout 交回：呼叫端寫成 $(...) 會在子 shell 裡補登，補登就丟了。值會印進繼續指令，所以不可問機密。
# 檢查函式收一個值；不合格時 stdout 印理由、回傳非 0。
ask_value() {
  local flag="" value="" def="" check="" q line why
  while (($# > 1)); do
    case "$1" in
      --flag) flag=$2 ;;
      --value) value=$2 ;;
      --default) def=$2 ;;
      --check) check=$2 ;;
      *) break ;;
    esac
    shift 2
  done
  q=$1
  if [[ -n "$value" ]]; then
    why=$(_ask_check "$check" "$value") || die_with 2 "$flag 的值無效：$value" "$why"
    ASK_VALUE=$value
    return 0
  fi
  require_tty "改用 $flag 指定，或在終端機中執行"
  while true; do
    printf '%s%s %s' "$ASK_MARK" "$q" "${def:+[$def] }" >&2
    IFS= read -r line || [[ -n "$line" ]] || _ask_eof "$flag"
    [[ -n "$line" ]] || line=$def
    [[ -n "$line" ]] || continue
    if why=$(_ask_check "$check" "$line"); then break; fi
    printf '%s\n' "$why" >&2
  done
  # shellcheck disable=SC2034 # ASK_VALUE 由呼叫端讀；沒用 ask_value 的腳本也逐字帶著這個區段
  ASK_VALUE=$line
  resume_arg "$flag" "$line"
}

# _ask_check 函式 值：沒給檢查函式就通過；給了就照它的結果，理由走 stdout。
_ask_check() { [[ -z "$1" ]] || "$1" "$2"; }

# _ask_eof 旗標：讀到輸入結束就是放棄，印繼續指令讓操作者補上旗標重跑。
_ask_eof() {
  printf '\n%s✗ 已取消：沒有讀到 %s 的值%s\n' "$RED$BOLD" "$1" "$RESET" >&2
  print_resume
  exit 1
}
# ---- END ops-lib ----

# 絕對路徑：腳本中途 cd 之後，--help、選單與分派仍讀得到自己。
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/${BASH_SOURCE[0]##*/}"
SCRIPT_NAME="${SELF##*/}"
REPO="$(cd "$(dirname "$SELF")/.." && pwd)"

# --help 的唯一來源：檔頭的 `#/` 行（去掉前綴）。
usage() { sed -n 's/^#\/ \{0,1\}//p' "$SELF"; }
usage_error() { usage >&2; die_with 2 "$@"; }

# 子命令表：只認「#/」加三個空格縮排、接小寫名稱的行。
table_rows() { sed -n 's/^#\/   \([a-z][a-z0-9-]*\)[[:space:]].*$/\1/p' "$SELF"; }
table_desc() { sed -n "s/^#\/   $1[[:space:]]\{1,\}//p" "$SELF"; }

# 子命令標籤：子命令列的描述以「[詞 詞]」開頭就是標籤，詞由作者自由命名、只給人看（建議見 TAGS.md）。
# 選單照宣告順序印並補齊欄位；`#/` 列要手動補空白對齊，--help 原樣印。

# tag_list 名稱：照宣告順序印出該列的標籤，每行一個；沒有標籤不印。
tag_list() {
  local line words=()
  line=$(table_desc "$1" | sed -n 's/^\[\([^]]*\)\].*$/\1/p')
  if read -ra words <<<"$line"; then :; fi
  if ((${#words[@]})); then printf '%s\n' "${words[@]}"; fi
}

# tag_cell 名稱：選單與 --help 共用的標籤文字，例 `[停機 提權]`；沒有標籤印空字串。
tag_cell() {
  local words=()
  mapfile -t words < <(tag_list "$1")
  ((${#words[@]})) || return 0
  printf '[%s]' "${words[*]}"
}

# cell_width 文字：顯示欄寬。ASCII 一字 1 欄；其餘當中日韓字（C locale 下 3 位元組、顯示 2 欄），近似值、夠補空白。
cell_width() {
  local LC_ALL=C s=$1 ascii
  ascii=${s//[^ -~]/}
  printf '%d' "$(((${#s} - ${#ascii}) * 2 / 3 + ${#ascii}))"
}

# menu_items：選單的項目，每列「名稱 標籤欄 描述」，依子命令表順序；編號由 select_one 加上。
# 最後多一列「help 顯示說明」給 select_one --help-with 畫成 0 號列，與子命令列同一套欄位。
# table_desc 吃掉名稱後的所有空白，所以標籤欄由這裡補齊到全表最寬；全表都沒有標籤就不留這一欄。
menu_items() {
  local name w maxw=0
  while IFS= read -r name; do
    w=$(cell_width "$(tag_cell "$name")")
    if ((w > maxw)); then maxw=$w; fi
  done < <(table_rows)
  while IFS= read -r name; do
    menu_row "$maxw" "$name" "$(tag_cell "$name")" "$(table_desc "$name" | sed 's/^\[[^]]*\] *//')"
  done < <(table_rows)
  menu_row "$maxw" help "" "顯示說明"
}

# menu_row 標籤欄寬 名稱 標籤欄 描述：排一列選單；欄寬 0 表示全表沒有標籤，不留這一欄。
menu_row() {
  if (($1)); then
    printf '%-10s %s%*s %s\n' "$2" "$3" "$(($1 - $(cell_width "$3")))" "" "$4"
  else
    printf '%-10s %s\n' "$2" "$4"
  fi
}

# run_menu：先選動作（一次 select_one）；代理在動作裡再選，選完由 resolve_agents 印等價指令（FROM_MENU）。取消 exit 1。
# 取消直接 exit、呼叫端不以 `||` 接它：函式在 `||` 左側時 errexit 失效，子命令失敗會被吞掉。
run_menu() {
  local idx items=()
  FROM_MENU=1
  mapfile -t items < <(menu_items)
  idx=$(select_one --help-with usage "要做什麼？" "${items[@]}") || exit 1
  run_command "$(table_rows | sed -n "${idx}p")"
}

# 身分探針：EUID 是唯讀變數、測試改不了，所以包成函式，測試覆寫它（比照 _is_tty）。
_is_root() { ((EUID == 0)); }

# refuse_sudo_run：以 sudo 跑整支（root 且有 SUDO_USER）一律拒絕，不分子命令；真正的 root（排程、容器、CI）照常放行。
# 整支以 root 跑，寫進 repo 與家目錄的檔案會變成 root 所有，所以分派器在進任何子命令前擋。
refuse_sudo_run() {
  _is_root && [[ -n "${SUDO_USER:-}" ]] || return 0
  die_with 2 "不要用 sudo 執行這支腳本：整支以 root 跑，寫進 repo 與家目錄的檔案會變成 root 所有" \
    "需要 root 的指令由腳本自己經 sudo 執行；改用：$(print_resume 2>&1)"
}

# require_elevation：需要 root 的子命令在第一行呼叫，密碼提示出現在任何動作之前。
# 沒有終端機時只試免密碼（sudo -n），不卡在密碼提示；--dry-run 不豁免：呼叫早於子命令解析參數。
require_elevation() {
  local name=${RESUME_CMD:-?}
  _is_root && return 0
  if _is_tty 0; then
    sudo -v || die "無法取得 sudo 憑證，子命令 $name 沒有執行" "確認密碼與 sudo 權限後重跑"
    return 0
  fi
  sudo -n true 2>/dev/null && return 0
  die_with 2 "子命令 $name 需要提權，但沒有終端機可輸入 sudo 密碼" \
    "在 sudoers 為這支腳本用到的指令設定 NOPASSWD" "或在終端機執行：$(print_resume 2>&1)"
}

run_command() {
  local name=$1
  shift
  RESUME_CMD=$name; RESUME_ARGS=("$@")
  # 整行精確比對；不用空白拼接，否則含空白的名稱會同時對上兩列。
  if ! table_rows | grep -Fx -- "$name" >/dev/null; then
    usage_error "未知子命令：$name" "用 --help 查看可用的子命令"
  fi
  refuse_sudo_run
  "cmd_${name//-/_}" "$@"
}

# run DRY 指令...：先印將執行的指令；DRY=1 時到此為止。會改系統的動作都走它。
run() {
  local dry=$1
  shift
  printf '+ %s\n' "$*"
  if [[ "$dry" != 1 ]]; then "$@"; fi
}

# as_root DRY 指令...：只有這一行以 root 執行，其餘留在操作者身分，寫出的檔案歸操作者。用法同 run。
# 已是 root 就不加 sudo；沒有終端機加 -n，不卡在密碼提示（憑證已由 require_elevation 先取得）。
as_root() {
  local dry=$1
  shift
  if _is_root; then run "$dry" "$@"; return; fi
  if _is_tty 0; then run "$dry" sudo "$@"; return; fi
  run "$dry" sudo -n "$@"
}

# ---- 代理與技能 ----
AGENT_NAMES=(claude copilot codex)
AGENTS=()
GIVEN=()
DRY=0
# YES 由 ops-lib 的 confirm_change 讀；manage.sh 沒有要確認的子命令，-y 只為相容舊呼叫而收下。
YES=0
FROM_MENU=0
SKILLS=()

# 代理各自的個人技能目錄。Codex 讀 ~/.agents/skills；Copilot 也讀這裡，
# 但 Copilot 改連自己的目錄，避免同一個技能被載入兩次。
dest_for() {
  case "$1" in
    claude) echo "$HOME/.claude/skills" ;;
    copilot) echo "$HOME/.copilot/skills" ;;
    codex) echo "$HOME/.agents/skills" ;;
  esac
}

resolve_directory() { (cd -P "$1" 2>/dev/null && pwd); }

# 取得作業系統名稱：獨立成函式，測試覆寫它來模擬 Git Bash。
_os_name() { uname -s; }

# Git Bash / MSYS 的 ln -s 會退化成「複製目錄」而不是建連結，
# 複製品不會跟著 repo 更新 —— 靜默地裝出一份會過期的技能。--help 不經過這裡。
refuse_msys() {
  case "$(_os_name)" in
    MINGW* | MSYS* | CYGWIN*)
      die_with 1 "Git Bash / MSYS 下的 ln -s 會複製而非連結" \
        "改用 PowerShell：.\\scripts\\manage.ps1 $*" ;;
  esac
}

load_skills() {
  local skill
  SKILLS=()
  shopt -s nullglob
  for skill in "$REPO"/skills/core/*/ "$REPO"/skills/draft/*/; do SKILLS+=("${skill%/}"); done
  shopt -u nullglob
}

# has_skill 名稱：逐一與技能資料夾名整串比對；不用空白拼接（含空白的名稱會同時對上兩個）。
has_skill() {
  local skill
  for skill in ${SKILLS[@]+"${SKILLS[@]}"}; do
    if [[ "${skill##*/}" == "$1" ]]; then return 0; fi
  done
  return 1
}

# 目標落在本 repo 的 core/ 或 draft/ 底下就算本 repo 管理，不要求目標仍存在：
# 技能畢業或封存後舊連結成了斷鏈，它仍是本 repo 建的，要能被替換或移除。
is_managed_skill_link() {
  [ -L "$1" ] || return 1
  local target parent
  target="$(readlink "$1")"
  case "$target" in /*) ;; *) target="$(dirname "$1")/$target" ;; esac
  parent="$(resolve_directory "$(dirname "$target")")" || return 1
  [ "$parent" = "$(resolve_directory "$REPO/skills/core")" ] ||
    [ "$parent" = "$(resolve_directory "$REPO/skills/draft")" ]
}

# 防呆：$dest 本身若指回這個 repo，會把連結寫進 repo 自己的樹裡。
# 比對到路徑邊界：只寫 "$REPO"* 會把隔壁的 "$REPO-other" 也當成本 repo。
guard_dest() {
  local resolved
  [ -L "$1" ] || return 0
  resolved="$(resolve_directory "$1")" || return 0
  case "$resolved" in
    "$REPO" | "$REPO"/*) die "$1 指向本 repo（$resolved）" "移除它再重跑" ;;
  esac
}

# 與 repo 技能同名、卻不由本 repo 管理的項目，一行一個。
list_conflicts() {
  local skill link
  for skill in ${SKILLS[@]+"${SKILLS[@]}"}; do
    link="$1/${skill##*/}"
    if { [ -e "$link" ] || [ -L "$link" ]; } && ! is_managed_skill_link "$link"; then
      printf '%s\n' "$link"
    fi
  done
}

# 本 repo 建立的連結（含斷鏈與已不在 core/、draft/ 的過期連結），一行一個。
list_owned_links() {
  local link
  [ -d "$1" ] || return 0
  while IFS= read -r -d '' link; do
    # 名稱含換行的連結不可能是技能資料夾名；下游逐行讀取會把它拆成兩個路徑去 rm，所以直接略過。
    case "$link" in *$'\n'*) continue ;; esac
    if is_managed_skill_link "$link"; then printf '%s\n' "$link"; fi
  done < <(find "$1" -mindepth 1 -maxdepth 1 -type l -print0)
}

# 技能封存或改名後的殘影：本 repo 建的、但名字已不在技能表裡。
list_stale_links() {
  local link
  while IFS= read -r link; do
    if ! has_skill "${link##*/}"; then printf '%s\n' "$link"; fi
  done < <(list_owned_links "$1")
}

# ---- 解析參數與選代理 ----
# parse_agent_args 子命令 收--dry-run 收-y 參數...：後兩個是 0／1。選項填 DRY、YES；
# 不以 - 開頭的參數都是代理名稱，原樣收進 GIVEN，由 resolve_agents 交給 pick_by_name 比對。
parse_agent_args() {
  local name=$1 dry_ok=$2 yes_ok=$3 arg
  shift 3
  GIVEN=(); DRY=0; YES=0
  for arg in "$@"; do
    case "$arg" in
      -h | --help) usage; exit 0 ;;
      --dry-run) ((dry_ok)) || usage_error "$name 不支援 --dry-run" "用 --help 查看用法"; DRY=1 ;;
      -y | --yes) ((yes_ok)) || usage_error "$name 不支援 $arg" "用 --help 查看用法"; YES=1 ;;
      -*) usage_error "$name 未知的參數：$arg" "選項見 --help" ;;
      *) GIVEN+=("$arg") ;;
    esac
  done
}

# pick_agents 子命令 動詞：stdout 印選中的代理編號（同 multiselect）。給了名稱就比對、不認得的結束碼 2；
# 沒給就在終端機上多選，已有本 repo 連結的代理預設勾選，Enter 才算選定；沒終端機結束碼 2，取消（q、沒選、EOF）結束碼 1。
pick_agents() {
  local name=$1 verb=$2 picks
  if ((${#GIVEN[@]})); then
    picks=$(pick_by_name 代理 "$(IFS=,; printf '%s' "${GIVEN[*]}")" "${AGENT_NAMES[@]}") || exit $?
  else
    _is_tty 0 || usage_error "沒有指定代理" "例：$SCRIPT_NAME $name claude；或在終端機中執行以互動選擇"
    picks=$(multiselect --checked "$(agents_with_links)" "要${verb}哪些代理？" "${AGENT_NAMES[@]}") ||
      die "已取消" "沒有選任何代理，什麼都沒做"
  fi
  printf '%s\n' "$picks"
}

# agents_with_links：已有本 repo 建立的連結的代理編號，一行一個；三個子命令共用的預設勾選。
agents_with_links() {
  local i
  for i in "${!AGENT_NAMES[@]}"; do
    if [ -n "$(list_owned_links "$(dest_for "${AGENT_NAMES[i]}")")" ]; then printf '%d\n' "$((i + 1))"; fi
  done
}

# resolve_agents 子命令 動詞：兩條路產生同樣的編號，共用這段收尾填 AGENTS。
# 互動選來的代理補登進繼續指令，失敗重跑不必再選；從選單進來的，接著印等價指令。
resolve_agents() {
  local picks idx
  picks=$(pick_agents "$@") || exit $?
  AGENTS=()
  for idx in $picks; do AGENTS+=("${AGENT_NAMES[idx - 1]}"); done
  if ((${#GIVEN[@]})); then return 0; fi
  printf '即將%s：%s\n' "$2" "$(join_agents)" >&2
  resume_arg "${AGENTS[@]}"
  if ((FROM_MENU)); then print_resume; fi
}

join_agents() {
  local out
  out="$(printf '%s, ' "${AGENTS[@]}")"
  printf '%s' "${out%, }"
}

# prepare 子命令 動詞 收--dry-run 收-y 參數...：三個子命令共用的開場，依序解析參數、擋 MSYS、載入技能、決定代理。
prepare() {
  local name=$1 verb=$2
  parse_agent_args "$name" "$3" "$4" "${@:5}"
  refuse_msys "$name" ${GIVEN[@]+"${GIVEN[@]}"}
  load_skills
  resolve_agents "$name" "$verb"
}

print_install_hint() {
  local agent
  for agent in "${AGENTS[@]}"; do
    # $ask-luca 是要原樣印給使用者的技能呼叫語法，不是要展開的變數
    # shellcheck disable=SC2016
    case "$agent" in
      claude) echo "Claude Code：重開後輸入 /ask-luca 確認。" ;;
      copilot)
        echo "Copilot：重開後問「有哪些 skills 可以用？」確認。"
        echo "注意：Copilot 不支援 disable-model-invocation，編排型技能"
        echo "（implement、to-tickets…）在那邊會變成代理可自行呼叫。"
        ;;
      codex) echo 'Codex：重開後輸入 /skills 查看，並用 $ask-luca 明確呼叫技能。' ;;
    esac
  done
}

# ---- install ----
prune_stale() {
  local link
  while IFS= read -r link; do
    if run "$DRY" rm -- "$link"; then pass "pruned stale ${link##*/}"; else fail "${link##*/}：移除失敗"; fi
  done < <(list_stale_links "$1")
}

install_agent() {
  local agent=$1 dest skill link conflicts
  dest="$(dest_for "$agent")"
  guard_dest "$dest"

  conflicts="$(list_conflicts "$dest")"
  if [ -n "$conflicts" ]; then
    fail "$agent 無法安裝：以下同名技能不由本 repo 管理，未做任何變更：$(printf '%s' "$conflicts" | tr '\n' ' ')"
    return 0
  fi

  step "$agent : $dest"
  if ! run "$DRY" mkdir -p -- "$dest"; then fail "$agent 無法建立目錄：$dest"; return 0; fi
  for skill in ${SKILLS[@]+"${SKILLS[@]}"}; do
    link="$dest/${skill##*/}"
    # -n：已存在的連結被當成檔案本身替換，而不是跟進去在目標資料夾裡再建一個。
    if run "$DRY" ln -sfn "$skill" "$link"; then
      pass "linked [$(basename "$(dirname "$skill")")] ${skill##*/}"
    else
      fail "${skill##*/}：連結失敗"
    fi
  done
  prune_stale "$dest"
}

cmd_install() {
  local agent
  prepare install 安裝 1 0 "$@"
  for agent in "${AGENTS[@]}"; do install_agent "$agent"; done
  if ((N_FAIL == 0)); then print_install_hint; fi
  finish
}

# ---- uninstall ----
uninstall_agent() {
  local agent=$1 dest link links
  dest="$(dest_for "$agent")"
  guard_dest "$dest"
  step "$agent : $dest"
  while IFS= read -r link; do
    warn "略過（不由本 repo 管理）：$link"
  done < <(list_conflicts "$dest")
  # 先列完再刪：邊讀目錄邊刪，find 會不會回報剛刪掉的項目沒有保證。
  links="$(list_owned_links "$dest")"
  if [ -z "$links" ]; then skip "$agent 沒有本 repo 建立的連結"; return 0; fi
  while IFS= read -r link; do
    if run "$DRY" rm -- "$link"; then pass "removed ${link##*/}"; else fail "${link##*/}：移除失敗"; fi
  done <<<"$links"
}

cmd_uninstall() {
  local agent
  prepare uninstall 移除 1 1 "$@"
  for agent in "${AGENTS[@]}"; do uninstall_agent "$agent"; done
  finish
}

# ---- status ----
# 唯讀：把一個代理的技能目錄分成 缺少／斷鏈／同名衝突／過期 四種異常，全無異常才算正常。
status_agent() {
  local agent=$1 dest skill name link clean=1
  local missing=() broken=() conflict=() stale=()
  dest="$(dest_for "$agent")"
  step "$agent : $dest"
  for skill in ${SKILLS[@]+"${SKILLS[@]}"}; do
    name=${skill##*/}
    link="$dest/$name"
    if [ ! -e "$link" ] && [ ! -L "$link" ]; then missing+=("$name")
    elif ! is_managed_skill_link "$link"; then conflict+=("$name")
    elif [ ! -f "$link/SKILL.md" ]; then broken+=("$name")
    fi
  done
  while IFS= read -r link; do stale+=("${link##*/}"); done < <(list_stale_links "$dest")
  report_problem "$agent" '缺少（跑 install 補上）' ${missing[@]+"${missing[@]}"} && clean=0
  report_problem "$agent" '斷鏈（跑 install 重連）' ${broken[@]+"${broken[@]}"} && clean=0
  report_problem "$agent" '同名但不由本 repo 管理（install 會拒絕，請自行處理）' ${conflict[@]+"${conflict[@]}"} && clean=0
  report_problem "$agent" '過期連結（技能已封存或改名，跑 install 或 uninstall 清掉）' ${stale[@]+"${stale[@]}"} && clean=0
  if ((clean)); then pass "$agent 的 ${#SKILLS[@]} 個技能都已連結"; fi
}

# report_problem 代理 標籤 名稱...：有名稱才記一筆 fail 並回傳 0（表示有異常），沒有就回傳 1。
report_problem() {
  local agent=$1 label=$2 names
  shift 2
  (($#)) || return 1
  names="$(printf '%s, ' "$@")"
  fail "$agent $label：${names%, }"
}

cmd_status() {
  local agent
  prepare status 檢查 0 0 "$@"
  for agent in "${AGENTS[@]}"; do status_agent "$agent"; done
  finish
}

main() {
  case "${1:-}" in
    -h | --help) usage ;;
    "")
      if _is_tty 0; then
        run_menu
      else
        usage_error "未指定子命令" "帶上子命令，或在終端機中執行以進入選單"
      fi
      ;;
    # 代理名稱單獨當子命令，等同 install 該代理（PR-INSTALL-05）。
    claude | copilot | codex) run_command install "$@" ;;
    -*) usage_error "未知選項：$1" "用 --help 查看用法" ;;
    *) run_command "$@" ;;
  esac
}

if [[ "${MANAGE_LIB:-}" != "1" ]]; then main "$@"; fi
