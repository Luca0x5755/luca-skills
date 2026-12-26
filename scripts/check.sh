#!/usr/bin/env bash
# 不變量檢查：CLAUDE.md 裡能由機器判定的規則。沒有對應編號的規則靠 review。
# 這裡只放靜態不變量：Stop hook 在不變量表面有未提交變更時跑它（見 hooks/HOOKS.md），行為測試會讓它拖到數分鐘。
# 行為測試住在 tests/test-tooling.sh，兩邊共用編號；空號不補，新檢查往後編。
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
err() { echo "  ✗ $*"; fail=1; }
ok()  { echo "  ✓ $*"; }

list_dirs() { [ -d "$1" ] && find "$1" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort || true; }

core=$(list_dirs skills/core)
draft=$(list_dirs skills/draft)
archive=$(list_dirs skills/archive)

echo "[1] 每個技能資料夾都有 SKILL.md，且 name 與資料夾名一致"
for bucket in core draft archive; do
  for n in $(list_dirs "skills/$bucket"); do
    f="skills/$bucket/$n/SKILL.md"
    [ -f "$f" ] || { err "$bucket/$n 沒有 SKILL.md"; continue; }
    name=$(sed -n 's/^name:[[:space:]]*//p' "$f" | head -1 | tr -d '\r')
    desc=$(sed -n 's/^description:[[:space:]]*//p' "$f" | head -1 | tr -d '\r')
    [ "$name" = "$n" ] || err "$f: name=\"$name\" 與資料夾名 \"$n\" 不符"
    [ -n "$desc" ] || err "$f: 缺 description"
  done
done
[ $fail -eq 0 ] && ok "共 $(echo "$core" | grep -c . ) 個 core 技能"

echo "[2] core 技能全部在 README.md 有連結"
for n in $core; do
  grep -qF "(./skills/core/$n/SKILL.md)" README.md || err "README.md 缺少 $n 的連結"
done

echo "[3] draft 技能全部在 README.md 有連結（試用中小節）；archive 不得出現"
for n in $draft; do
  grep -qF "(./skills/draft/$n/SKILL.md)" README.md || err "README.md 缺少試用技能 $n 的連結"
done
for n in $archive; do
  grep -qF "skills/archive/$n" README.md && err "README.md 不該提到已封存技能 $n"
done

echo "[4] plugin.json 的 skills 陣列 == core 集合"
declared=$(sed -n 's|.*"\./skills/core/\([^"]*\)".*|\1|p' .claude-plugin/plugin.json | sort)
if [ "$declared" != "$core" ]; then
  err "plugin.json 與 skills/core 不一致"
  diff <(echo "$core") <(echo "$declared") | sed 's/^/      /'
fi

echo "[5] plugin.json 與 package.json 的 version 相等"
pv=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' package.json | head -1)
gv=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' .claude-plugin/plugin.json | head -1)
[ "$pv" = "$gv" ] || err "version 不同步：package.json=$pv, plugin.json=$gv"

echo "[10] hook 三方對齊：settings.json ↔ hooks/ 目錄 ↔ HOOKS.md，缺一即紅"
if [ ! -f hooks/HOOKS.md ]; then
  err "hooks/HOOKS.md 不存在 — hook 地圖是規則的一部分"
else
  for h in hooks/*.sh; do
    b=$(basename "$h")
    case "$b" in test-*) continue ;; esac
    grep -qF "hooks/$b" .claude/settings.json || err "$b 在 hooks/ 但沒掛進 .claude/settings.json"
    grep -q "^## $b" hooks/HOOKS.md || err "$b 在 hooks/ 但 HOOKS.md 沒有它的條目（## $b）"
  done
  for b in $(sed -n 's/^## \(.*\.sh\)$/\1/p' hooks/HOOKS.md); do
    [ -f "hooks/$b" ] || err "HOOKS.md 記載 $b，但 hooks/$b 不存在 — 地圖在說謊"
  done
  for b in $(grep -o 'hooks/[a-z-]*\.sh' .claude/settings.json | sed 's|hooks/||' | sort -u); do
    [ -f "hooks/$b" ] || err "settings.json 掛載 $b，但 hooks/$b 不存在 — 掛載在說謊"
  done
fi

echo "[14] setup-skills/SKILL.md ≤ 150 行"
d=skills/core/setup-skills
n=$(wc -l < "$d/SKILL.md")
[ "$n" -le 150 ] || err "$d/SKILL.md 有 $n 行，超過 150 — 細節往 CHECKS.md 拆"

echo "[21] README 錨點：README 內部與 repo 內 .md 連進 README.md#… 的連結，都對得到標題"
# 錨點規則仿 github-slugger（GitHub 實際渲染結果已核對）：小寫、刪標點／符號／分隔字元（保留 - 與空白）、空白換 -、重名加 -1、-2…
anchors=$(perl -CSD -ne '
  $fence = !$fence if /^\s*```/; next if $fence;
  next unless s/^#{1,6}[ \t]+//; chomp; s/\r//; s/[ \t]+#*[ \t]*$//;
  $_ = lc; s/(?![- ])(?!\p{Alphabetic})[\p{No}\p{Ps}\p{Pe}\p{Pi}\p{Pf}\p{Po}\p{Pd}\p{S}\p{Cc}\p{Co}\p{Cf}\p{Cn}\p{Z}]//g; s/ /-/g;
  $n = $seen{$_}++; print $n ? "$_-$n\n" : "$_\n";' README.md)
check_anchor() {  # $1 = 出處，$2 = 錨點
  printf '%s\n' "$anchors" | grep -qxF -- "$2" || err "$1 連到 README.md#$2，但 README 沒有這個標題 — 改了標題就同步改連結"
}
while IFS= read -r a; do [ -n "$a" ] && check_anchor README.md "$a"; done \
  < <(grep -oP '\]\(#\K[^)]+' README.md)
while IFS= read -r f; do
  while IFS= read -r link; do
    target=$(realpath -m --relative-to=. "$(dirname "$f")/${link%%#*}")
    [ "$target" = README.md ] && check_anchor "$f" "${link#*#}"
  done < <(grep -oP '\]\(\K[^)#]*README\.md#[^)]+' "$f")
done < <(git ls-files '*.md' | grep -vx README.md)

echo "[29] 測試只住頂層 tests/：scripts/、hooks/ 頂層不得有 test-*"
# 入口與測試混在同一層，找腳本的人要在一堆 test-* 裡翻；測試一律收進 tests/<來源資料夾名>/
stray=$(find scripts hooks -maxdepth 1 -type f -name 'test-*' 2>/dev/null | sort)
[ -n "$stray" ] && err "這些測試不該在入口資料夾頂層 — 搬進 tests/<來源資料夾名>/：$(printf '%s\n' "$stray" | tr '\n' ' ')"

# 範本的複本要帶範本全文（去掉 CR 再比，不經 printf/echo 轉換）；範本不見了也算紅，否則空字串永遠比對得到
check_copy() {  # $1 = setup-skills 的範本，$2 = 本 repo 的複本
  local tpl=skills/core/setup-skills/$1 a b
  [ -s "$tpl" ] || { err "$tpl 不存在或是空檔 — $2 沒有正本可比對"; return; }
  a=$(tr -d '\r' < "$tpl"); b=$(tr -d '\r' < "$2" 2>/dev/null)
  [[ $b == *"$a"* ]] || err "$2 沒有帶 $tpl 的全文 — 本 repo 也要原封不動裝上"
}

echo "[30] docs/agents/domain.md 帶現行文件分類範本與 capability 檔形狀的全文"
check_copy docs-classification.md docs/agents/domain.md
check_copy capability-shape.md docs/agents/domain.md

echo "[33] git-merge 的指令：沒有 git push，有 git merge --abort 與 git commit -F"
f=skills/core/git-merge/SKILL.md
if [ ! -f "$f" ]; then
  err "$f 不存在 — CLAUDE.md 的合併 commit 例外指向它"
else
  # 例外只准本機合併 commit：任何 push 字樣都算放寬
  grep -qF 'git push' "$f" && err "$f 出現 git push — 例外只准本機合併 commit，推送歸 /git-pr"
  grep -qF 'git merge --abort' "$f" || err "$f 缺少 git merge --abort — 解不了的衝突要能退回合併前"
  grep -qF 'git commit -F' "$f"     || err "$f 缺少 git commit -F — 合併 commit 要逐條記下解法"
fi

echo "[35] git-commit 的指令與觸發：沒有 git push，有 git commit -F 與 git switch -c，沒有 disable-model-invocation"
f=skills/core/git-commit/SKILL.md
if [ ! -f "$f" ]; then
  err "$f 不存在 — CLAUDE.md 的模型觸發提交通則指向它"
else
  # 模型自己觸發的 commit 只准停在本機：推送歸 /git-pr
  grep -qF 'git push' "$f" && err "$f 出現 git push — 模型觸發的提交只到本機，推送歸 /git-pr"
  grep -q '^disable-model-invocation:' "$f" && err "$f 帶 disable-model-invocation — git-commit 是模型觸發，其他技能要能用 Skill tool 載入它"
  grep -qF 'git commit -F' "$f" || err "$f 缺少 git commit -F — 訊息一律寫檔再傳"
  grep -qF 'git switch -c' "$f" || err "$f 缺少 git switch -c — 在 main／master 要先開分支"
fi

echo "[36] README 條目的 ⚡ ↔ frontmatter 沒有 disable-model-invocation（模型觸發）"
while IFS= read -r line; do
  path=$(printf '%s\n' "$line" | sed -nE 's#^- \*\*\[[^]]+\]\(\./(skills/[^/]+/[^/]+/SKILL\.md)\)\*\*.*#\1#p')
  [ -n "$path" ] && [ -f "$path" ] || continue
  grep -q '^disable-model-invocation:[[:space:]]*true' "$path" && want=user || want=model
  case "$line" in *'** ⚡ '*) got=model ;; *) got=user ;; esac
  [ "$want" = "$got" ] || err "README.md 的 $path 條目標成 $got，frontmatter 是 $want — ⚡ 告訴讀者代理會不會自己叫用它"
done < <(grep -E '^- \*\*\[' README.md)

echo "[37] docs/agents/issue-tracker.md 帶議題分流範本的全文"
check_copy issue-routing.md docs/agents/issue-tracker.md

echo "[40] ops-script 文件大小：SKILL.md ≤ 150 行且 ≤ 12000 位元組、POWERSHELL.md ≤ 7000 位元組（不計 \r）"
# 行數上限擋不住超長行，文件就是這樣長肥的；不計 \r，Windows 的 CRLF checkout 不影響
d=$(ls -d skills/*/ops-script 2>/dev/null | head -1)
if [ -n "$d" ]; then
  n=$(wc -l < "$d/SKILL.md")
  [ "$n" -le 150 ] || err "$d/SKILL.md 有 $n 行，超過 150 — 往同資料夾的參考檔拆"
  for pair in SKILL.md:12000 POWERSHELL.md:7000; do
    f=$d/${pair%%:*} cap=${pair##*:}
    n=$(tr -d '\r' < "$f" | wc -c)
    [ "$n" -le "$cap" ] || err "$f 有 $n 位元組，超過 $cap — 刪掉骨架已做到的內部行為與重述，別調高上限"
  done
fi
echo
if [ $fail -eq 0 ]; then echo "全部通過。"; else echo "檢查未通過，見上列 ✗。"; fi
exit $fail
