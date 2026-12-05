#!/usr/bin/env bash
# Usage: check-retired.sh <base-sha>
# 分支淨差異刪掉 setup-skills 的範本檔，該檔名就得出現在 retired.md 的「來源」欄 —
# 否則下游專案的複製檔變成退役產物，卻沒有清單告訴 /setup-skills 去找。
# 改名算刪除（--no-renames）：範本改名，下游的目標路徑多半跟著變。
# Fails closed：base 無效或 git 出錯一律 exit 2，不靜默放行。

d=skills/core/setup-skills
base="${1:-}"
if [ -z "$base" ] || ! git rev-parse --verify -q "$base^{commit}" >/dev/null; then
  echo "check-retired: cannot resolve base commit '$base'. Pass the PR's base sha: check-retired.sh <base-sha>." >&2
  exit 2
fi

deleted=$(git -c core.quotepath=false diff --no-renames --diff-filter=D --name-only "$base...HEAD" -- ":(top)$d") || {
  echo "check-retired: git diff against '$base' failed (shallow checkout? unrelated history?). The workflow must check out with fetch-depth: 0." >&2
  exit 2
}

# retired.md 表格第 3 欄（來源），去掉反引號與空白
sources=$(git show "HEAD:$d/retired.md" 2>/dev/null | awk -F'|' 'NF > 5 { gsub(/[` ]/, "", $4); print $4 }')

missing=()
while IFS= read -r f; do
  [ -n "$f" ] || continue
  b=${f##*/}
  case $b in SKILL.md | CHECKS.md | retired.md) continue ;; esac
  grep -qxF -- "$b" <<<"$sources" || missing+=("$f")
done <<<"$deleted"

if [ ${#missing[@]} -gt 0 ]; then
  {
    echo "check-retired: this branch deletes setup-skills templates that $d/retired.md does not list:"
    printf '  %s\n' "${missing[@]}"
    echo "Downstream projects still hold the copies. Add one row per template to retired.md"
    echo "(類型 | 目標 | 來源 | 起始版本 | 處理), with the template's file name in the 來源 column."
  } >&2
  exit 1
fi
