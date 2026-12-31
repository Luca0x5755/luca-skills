#!/usr/bin/env bash
# 行為測試：hook、安裝器、setup-skills 模板、ops-script 骨架、code-review 的測試完整性腳本與 wizard 範本。編號與 check.sh 共用，
# [8]、[11]、[25]–[27]、[43]、[44] 住這裡；check.sh 只放靜態不變量。
# PowerShell 測試只在 Windows 跑：[28] 骨架測試由 CI 的 windows.yml 跑，不在這裡。
# 這些測試慢，不進 Stop hook，由 CI 跑；本機改了受測檔案（hooks/、scripts/、
# setup-skills 模板、ops-script 骨架、code-review 腳本、wizard 範本）就手動跑一次 — 在 Linux（Windows 上用 WSL）跑，不用 Git Bash；
# 本機跑不了就交給 CI。
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
err() { echo "  ✗ $*"; fail=1; }

run_test() {  # run_test <測試路徑>：通過就安靜；失敗就印出它的輸出，CI 記錄才看得到原因
  local out
  out=$(bash "$1" 2>&1) && return
  err "$1 未過，輸出如下"
  printf '%s\n' "$out" | sed 's/^/      /'
}

echo "[8] hooks/ 每支 hook 在 tests/hooks/ 都有對應測試且跑綠；hook 寫 log 用 >>，不用 tee"
for h in hooks/*.sh; do
  b=$(basename "$h")
  case "$b" in test-*) continue ;; esac
  t="tests/hooks/test-$b"
  if [ ! -f "$t" ]; then err "$b 沒有對應測試 $t — 沒有檢查的 hook 會靜默腐爛"; continue; fi
  run_test "$t"
done
grep -lE '\btee\b' hooks/*.sh >/dev/null 2>&1 && err "hook 用 tee 寫 log 會把訊息漏進 stdout — 改用 >>：$(grep -lE '\btee\b' hooks/*.sh | tr '\n' ' ')"

echo "[11] 安裝器的安裝、移除、檢查：拒絕已移除的目標，且不覆寫、不刪外來同名技能"
# 這裡只測 manage.sh；manage.ps1 的測試在 Windows 跑（pwsh -File tests/scripts/test-manage.ps1，CI 的 windows.yml）。
run_test tests/scripts/test-manage.sh

echo "[25] setup-skills 的議題檢查模板"
run_test tests/scripts/test-issues-check.sh

echo "[26] setup-skills 的真相地圖檢查模板"
run_test tests/scripts/test-truth-map-check.sh

echo "[27] ops-script bash 骨架：CLI 與 LIB 兩個接縫的行為、語法、結構"
run_test tests/scripts/test-ops-script-skeleton.sh

echo "[43] code-review 的測試完整性腳本：真陽性會報、合法變更不亂報、壞輸入照樣 exit 0"
run_test tests/scripts/test-check-test-integrity.sh

echo "[44] wizard 範本：解不開的 .env 值不被清空，tput 缺能力不退出"
run_test tests/scripts/test-wizard-template.sh

echo
if [ $fail -eq 0 ]; then echo "全部通過。"; else echo "檢查未通過，見上列 ✗。"; fi
exit $fail
