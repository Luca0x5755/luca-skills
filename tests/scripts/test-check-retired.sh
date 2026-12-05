#!/usr/bin/env bash
# check-retired.sh 的回歸規格。每個案例在暫存假 repo 裡開一條分支、做一件事、commit，
# 再以 main 當 base 跑檢查，只看 exit code（與失敗時 stderr 是否點名檔案）。
# 行為變更必須先改這份規格 — 沒有檢查的規則不是規則，是願望。
# 執行：bash tests/scripts/test-check-retired.sh（tests/test-tooling.sh 會跑）
set -u
cd "$(dirname "$0")/../.."
CHECK="$PWD/scripts/check-retired.sh"

fail=0
tmp=$(mktemp -d)
trap 'cd / && rm -rf "$tmp"' EXIT
cd "$tmp" || exit 9
g() { git -c user.email=t@t -c user.name=t "$@"; }
git init -q && git symbolic-ref HEAD refs/heads/main && git config core.autocrlf false
d=skills/core/setup-skills
mkdir -p "$d"
for f in SKILL.md CHECKS.md keep.sh drop.sh drop.yml; do echo "$f" > "$d/$f"; done
cat > "$d/retired.md" <<'EOF'
| 類型 | 目標 | 來源 | 起始版本 | 處理 |
| --- | --- | --- | --- | --- |
| 檔案 | `.github/scripts/old.sh` | `old.sh` | 0.1.0 | 刪除 |
EOF
git add -A && g commit -q -m base
BASE=$(git rev-parse main)

verdict() {  # verdict <want-exit> <name> <got-exit>
  if [ "$3" = "$1" ]; then
    printf '  ✓ exit %s  %s\n' "$1" "$2"
  else
    printf '  ✗ want exit %s, got %s  %s\n' "$1" "$3" "$2"
    fail=1
  fi
}

n=0
# case_ <want-exit> <name> <shell body run on a fresh branch off main> [must-mention]
case_() {
  local want="$1" name="$2" body="$3" mention="${4:-}"
  n=$((n + 1))
  git switch -q main && git switch -q -c "t$n"
  eval "$body"
  git add -A && g commit -q --allow-empty -m "$name"
  local err code
  err=$(bash "$CHECK" "$BASE" 2>&1 >/dev/null)
  code=$?
  verdict "$want" "$name" "$code"
  if [ -n "$mention" ] && ! printf '%s' "$err" | grep -qF "$mention"; then
    printf '  ✗ stderr 沒有點名 %s\n' "$mention"
    fail=1
  fi
}

add_entry() {  # add_entry <來源檔名>
  printf '| 檔案 | `.github/x/%s` | `%s` | 0.5.0 | 刪除 |\n' "$1" "$1" >> "$d/retired.md"
}

case_ 1 "刪了範本、清單沒記 → 擋，並點名檔案" "git rm -q $d/drop.sh" 'drop.sh'
case_ 0 "刪了範本、同一分支補上清單 → 過" "git rm -q $d/drop.sh; add_entry drop.sh"
case_ 1 "刪兩個只記一個 → 擋，點名沒記的那個" "git rm -q $d/drop.sh $d/drop.yml; add_entry drop.sh" 'drop.yml'
case_ 1 "範本改名、清單沒記舊名 → 擋（改名算刪除）" "git mv $d/drop.sh $d/renamed.sh" 'drop.sh'
case_ 0 "刪了又加回（淨零）→ 過" "git rm -q $d/drop.sh; g commit -q -m tmp; echo drop.sh > $d/drop.sh"
case_ 0 "沒刪範本、只改內容 → 過" "echo more >> $d/keep.sh"
case_ 0 "刪 CHECKS.md（說明文件，不是範本）→ 過" "git rm -q $d/CHECKS.md"
case_ 0 "刪 setup-skills 以外的檔案 → 過" "mkdir -p other && echo x > other/a.sh && git add other && g commit -q -m add && git rm -q other/a.sh"

# base 無效：fail closed，不靜默放行
git switch -q t1
bash "$CHECK" deadbeef >/dev/null 2>&1; verdict 2 "base 無效 → exit 2" "$?"
bash "$CHECK" >/dev/null 2>&1; verdict 2 "沒給 base → exit 2" "$?"

# CI 可能跑在 C locale：retired.md 的中文表頭不能讓解析失明
LC_ALL=C bash "$CHECK" "$BASE" >/dev/null 2>&1; verdict 1 "LC_ALL=C 下刪了範本、清單沒記 → 仍擋" "$?"
git switch -q t2
LC_ALL=C bash "$CHECK" "$BASE" >/dev/null 2>&1; verdict 0 "LC_ALL=C 下清單有記 → 仍過" "$?"
git switch -q t1

# 從子目錄執行結果不變：pathspec 以 repo 根為準
(cd "$d" && bash "$CHECK" "$BASE" >/dev/null 2>&1); verdict 1 "從子目錄執行 → 結果同根目錄" "$?"

exit $fail
