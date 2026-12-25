#!/usr/bin/env bash
# check.sh 的回歸規格。每個案例拿一份 repo 副本、植入一個錯誤，再跑副本裡的 check.sh，
# 只看 exit code 與輸出是否點名錯誤。沒植入錯誤的副本必須是綠的，否則紅燈不算數。
# 執行：bash tests/scripts/test-check.sh（tests/test-tooling.sh 會跑）
set -u
cd "$(dirname "$0")/../.."

fail=0
tmp=$(mktemp -d)
trap 'cd / && rm -rf "$tmp"' EXIT

# 副本取工作樹的現況（含未提交的檔案），check.sh 有幾條讀 git 索引，所以要有自己的 git
mkdir "$tmp/base"
# -z：不然中文檔名會被 git 轉成跳脫字串，從副本裡無聲消失
git ls-files -coz --exclude-standard | while IFS= read -r -d '' f; do [ -f "$f" ] && printf '%s\0' "$f"; done \
  | tar -cf - --null -T - | tar -C "$tmp/base" -xf -
(cd "$tmp/base" && git init -q && git config core.autocrlf false && git add -A 2>/dev/null) || exit 9

n=0
# case_ <want-exit> <name> <在副本根目錄執行的 shell> [輸出必須點名的字串]
case_() {
  local want="$1" name="$2" body="$3" mention="${4:-}" out code dir
  n=$((n + 1)); dir="$tmp/c$n"
  cp -r "$tmp/base" "$dir"
  (cd "$dir" && eval "$body")
  if [ "$body" != : ] && diff -rq --exclude=.git "$tmp/base" "$dir" >/dev/null; then
    printf '  ✗ 沒有植入任何改動，這個案例沒在測東西  %s\n' "$name"; fail=1; return
  fi
  out=$(bash "$dir/scripts/check.sh" 2>&1); code=$?
  if [ "$code" != "$want" ]; then
    printf '  ✗ want exit %s, got %s  %s\n' "$want" "$code" "$name"; fail=1
    [ "$want" = 0 ] && printf '%s\n' "$out" | grep '✗' | sed 's/^/      /'
  elif [ -n "$mention" ] && ! printf '%s' "$out" | grep -qF -- "$mention"; then
    printf '  ✗ 輸出沒有點名「%s」  %s\n' "$mention" "$name"; fail=1
  else
    # C 語系下 [7] 本來就會紅，看不了 exit code，只看有沒有照樣點名
    if [ -n "$mention" ] && ! LC_ALL=C bash "$dir/scripts/check.sh" 2>&1 | grep -qF -- "$mention"; then
      printf '  ✗ LC_ALL=C 下沒有點名「%s」  %s\n' "$mention" "$name"; fail=1
    else
      printf '  ✓ exit %s  %s\n' "$want" "$name"
    fi
  fi
  rm -rf "$dir"
}

case_ 0 "沒有植入錯誤 → 過" :
case_ 1 "[4] plugin.json 多列一個 draft 技能 → 擋，並點名它" \
  "sed -i 's#\"./skills/core/ask-luca\",#&\n    \"./skills/draft/refactor\",#' .claude-plugin/plugin.json" 'skills/draft/refactor'
case_ 1 "[6] ask-luca 只剩 /implement-spec、沒有 /implement → 擋" \
  "perl -pi -e 's#/implement(?!-)#/x#g' skills/core/ask-luca/SKILL.md" 'ask-luca 沒有提到 /implement '
case_ 1 "[9] 圖上只剩 /implement-spec、沒有 /implement → 擋" \
  "perl -pi -e 's#/implement(?!-)#/x#g' assets/flow.svg assets/toolbox.svg" '技能 implement 不在任何一張圖上'
case_ 1 "[42] code-review 少了 Bug 軸 → 擋" \
  "sed -i '/^## 5. Bug axis/d' skills/core/code-review/SKILL.md" '缺少「## 5. Bug axis」'
case_ 1 "[42] implement 又逐票審查 → 擋" \
  "echo 'Call the Skill tool with \`code-review\` — mandatory.' >> skills/core/implement/SKILL.md" '又呼叫了 /code-review'

exit $fail
