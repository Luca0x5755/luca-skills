#!/usr/bin/env bash
# wizard template.sh 函式庫區的回歸規格：重跑時不得弄丟 .env 已存的值，終端機缺能力時不得無聲退出。
# 只取 STAGES 標記以上那段來 source，範例關卡不會執行。行為變更必須先改這份規格。
# 執行：bash tests/scripts/test-wizard-template.sh（tests/test-tooling.sh 會跑）；依賴 script（util-linux）模擬終端機。
set -u
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sed '/^# STAGES/,$d' skills/core/wizard/template.sh > "$tmp/lib.sh"
export ENV_FILE="$tmp/.env" LIB="$tmp/lib.sh"
fail=0
ok()  { printf '  ✓ %s\n' "$1"; }
bad() { fail=1; printf '  ✗ %s\n%s\n' "$1" "$(sed 's/^/      /' <<<"$2")"; }
# run <ask|ask_secret> <.env 內容> <輸入>：問 PW 再寫回；設定 out、code、env
run() {
  printf '%s\n' "$2" > "$ENV_FILE"
  out=$(printf "$3" | bash -c 'source "$LIB"; "$1" PW "Password"; write_env PW "$PW"' _ "$1" 2>&1); code=$?
  env=$(cat "$ENV_FILE")
}
# want <案例> <結束碼> <.env 內容>
want() { if [ "$code" = "$2" ] && [ "$env" = "$3" ]; then ok "$1"; else bad "$1 — want exit $2, $3" "exit $code, $env
$out"; fi; }

for f in ask ask_secret; do
  echo "[$f]"
  saved='PW="pa\$\$word"'
  run $f "$saved" '\nnew\n';  want "解不開的值：空 Enter 重問，新值才寫入" 0 "PW='new'"
  if grep -q "couldn't read the saved PW" <<<"$out"; then ok "解不開的值：重問前有警告"; else bad "解不開的值：重問前有警告" "$out"; fi
  run $f "$saved" '\n';       want "解不開的值：空 Enter 後 EOF → 失敗，原值不動" 1 "$saved"
  run $f "$saved" '';         want "解不開的值：直接 EOF → 失敗，原值不動" 1 "$saved"
  run $f "PW='it'\\''s'" '\n'; want "解得開的值：空 Enter 保留" 0 "PW='it'\\''s'"
  run $f 'OTHER=1' '\n';      want "沒存過的值：空 Enter 不重問" 0 "OTHER=1
PW=''"
done

echo "[終端機能力]"
mkdir "$tmp/bin"
# 假 tput：<失敗的能力> 回 1，colors 回 256，其餘成功
for cap in dim bold sgr0 setaf; do
  printf '#!/bin/sh\ncase "$1" in %s) exit 1;; colors) echo 256;; esac\n' "$cap" > "$tmp/bin/tput"; chmod +x "$tmp/bin/tput"
  out=$(PATH="$tmp/bin:$PATH" script -qec 'bash -c "source \"\$LIB\"; echo survived"' /dev/null </dev/null 2>&1)
  if grep -q survived <<<"$out"; then ok "tput $cap 失敗仍繼續"; else bad "tput $cap 失敗仍繼續" "$out"; fi
done

exit $fail
