#!/usr/bin/env bash
# 不變量檢查。CLAUDE.md 裡的每一條規則，在這裡都要有對應的檢查。
# 沒有檢查的規則不是規則，是願望。
# 這裡只放靜態不變量：Stop hook 在不變量表面有未提交變更時跑它（見 hooks/HOOKS.md），行為測試會讓它拖到數分鐘（[20] 強制）。
# 行為測試住在 tests/test-tooling.sh — 編號共用：[8]、[11] 是 hook 與安裝器測試，
# [25]–[28] 是 [12]、[13]、[23]、[24] 的測試；這裡留空號，[23]、[24] 沒有靜態部分。
# [28] 是 PowerShell 測試，只由 CI 的 windows.yml 跑。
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

echo "[6] 路由器 ask-luca 提到每一個 core 技能"
for n in $core; do
  [ "$n" = "ask-luca" ] && continue
  grep -qF "/$n" skills/core/ask-luca/SKILL.md || err "ask-luca 沒有提到 /$n — 路由器在說謊"
done

echo "[7] description 用繁體中文（core 與 draft；archive 不受約束）"
for bucket in core draft; do
  for n in $(list_dirs "skills/$bucket"); do
    f="skills/$bucket/$n/SKILL.md"
    [ -f "$f" ] || continue
    desc=$(sed -n 's/^description:[[:space:]]*//p' "$f" | head -1 | tr -d '\r')
    # 沒有任何 CJK 字元的 description 就是英文寫的
    grep -qP '[\x{4e00}-\x{9fff}]' <<< "$desc" || err "$f: description 不是中文 —「$desc」"
  done
done

echo "[9] 每個 core 與 draft 技能都出現在 flow.svg 或 toolbox.svg 其中之一"
# 先去掉標籤：折行的技能名被 <tspan> 切成兩段，連回來才比對得到
diagram_text=$(cat assets/flow.svg assets/toolbox.svg 2>/dev/null | perl -pe 's/<[^>]+>//g')
for n in $core $draft; do
  grep -qF -- "/$n" <<< "$diagram_text" \
    || err "技能 $n 不在任何一張圖上 — 補進 assets/flow.svg 或 assets/toolbox.svg"
done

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

echo "[12] setup-skills 的議題檢查模板：檔案在、SKILL.md 或 CHECKS.md 有引用、workflow 以 base.sha 呼叫腳本"
d=skills/core/setup-skills
for f in issues-check.yml check-issues.sh; do
  [ -f "$d/$f" ] || { err "$d/$f 不存在 — setup-skills Section F 要複製它"; continue; }
  grep -qF "$f" "$d/SKILL.md" "$d/CHECKS.md" 2>/dev/null || err "$d/SKILL.md 與 CHECKS.md 都沒有提到 $f — 模板沒人會裝"
done
grep -q 'check-issues\.sh' "$d/issues-check.yml" 2>/dev/null && grep -q 'base\.sha' "$d/issues-check.yml" 2>/dev/null \
  || err "$d/issues-check.yml 沒有以 base.sha 呼叫 check-issues.sh — 檢查會失明"

echo "[13] setup-skills 的真相地圖檢查模板：檔案在、SKILL.md 或 CHECKS.md 有引用、workflow 呼叫腳本"
d=skills/core/setup-skills
for f in truth-map-check.yml check-truth-map.sh; do
  [ -f "$d/$f" ] || { err "$d/$f 不存在 — setup-skills Section G 要複製它"; continue; }
  grep -qF "$f" "$d/SKILL.md" "$d/CHECKS.md" 2>/dev/null || err "$d/SKILL.md 與 CHECKS.md 都沒有提到 $f — 模板沒人會裝"
done
grep -q 'check-truth-map\.sh' "$d/truth-map-check.yml" 2>/dev/null \
  || err "$d/truth-map-check.yml 沒有呼叫 check-truth-map.sh — 檢查會失明"

echo "[14] setup-skills 的 capability 檔形狀：五部分齊、寫進 domain.md、只有一個家；SKILL.md 精瘦、F／G 細節在 CHECKS.md"
d=skills/core/setup-skills
shape=$d/capability-shape.md
retired='<ID> — retired：<理由>'
if [ ! -f "$shape" ]; then
  err "$shape 不存在 — capability 檔形狀沒有家"
else
  for part in '現況' '服務對象' \
              '## 規格章節' '- `<合訂本路徑>` <標題全文去掉標記>' '`docs/03_architecture_design.md`' '`docs/05_frontend_spec.md`' \
              '## Promises' '<ID> — <行為>' "$retired" '行首的 `- ` 可有可無' \
              '## 驗證' '選用' '整節省略'; do
    grep -qF -- "$part" "$shape" || err "$shape 缺少「$part」— 形狀不完整"
  done
fi
grep -F 'capability-shape.md' "$d/SKILL.md" | grep -F 'docs/agents/domain.md' >/dev/null \
  || err "$d/SKILL.md 沒有在同一行把 capability-shape.md 寫進 docs/agents/domain.md — 形狀沒人會裝"
for f in $(grep -rlF -- "$retired" skills/core skills/draft 2>/dev/null); do
  [ "$f" = "$shape" ] || err "$f 重述了 capability 檔形狀 — 形狀只住 $shape"
done
n=$(wc -l < "$d/SKILL.md")
[ "$n" -le 150 ] || err "$d/SKILL.md 有 $n 行，超過 150 — 細節往 CHECKS.md 拆"
grep -qF '(CHECKS.md)' "$d/SKILL.md" || err "$d/SKILL.md 沒有以相對路徑 (CHECKS.md) 連到檢查細節"
for sec in 'Section F' 'Section G'; do
  grep -q "^## $sec" "$d/CHECKS.md" 2>/dev/null || err "$d/CHECKS.md 沒有「## $sec」標題 — 細節沒搬過去"
  grep -qF "**$sec" "$d/SKILL.md" && err "$d/SKILL.md 仍有「**$sec」細節 — 搬走，不是複製"
done

echo "[15] to-architecture：孤兒規則交給 /setup-skills 的檢查、形狀從 domain.md 讀、清理走獨立 cut-commit"
f=skills/core/to-architecture/SKILL.md
grep -qF 'orphan and goes red' "$f" && err "$f 仍宣稱「orphan and goes red」— 改寫成由 /setup-skills 安裝的檢查擋下"
grep -qF 'blocked by the check /setup-skills installs' "$f" || err "$f 沒有說明標題標記由 /setup-skills 安裝的檢查擋下"
grep -qF 'docs/agents/domain.md' "$f" || err "$f 沒有指向 docs/agents/domain.md 讀 capability 檔形狀"
grep -qF 'cut-commit' "$f" || err "$f 沒有「改到的章節清理走獨立 cut-commit」規則"

echo "[16] frontend-spec：每頁四項、05 無打勾清單、只引用 ID、cut-commit、## Penpot 前置條件、形狀從 domain.md 讀"
f=skills/core/frontend-spec/SKILL.md
b=skills/core/frontend-spec/PAGE-BRIEF.md
# 只看 ## Shape 底下第一個 code fence 裡的頁面項目
items=$(awk '/^## Shape/{s=1} s&&/^```/{n++; if(n==2) exit; next} s&&n==1&&/^- \*\*/' "$f")
[ "$(grep -c '^- \*\*' <<<"$items")" -eq 4 ] || err "$f 的頁面範本不是恰好四項"
paste=$(grep -F "paste the page's" "$b")
for label in 'Story' 'Dominant region' 'Promise IDs' 'Boards'; do
  grep -qF -- "- **$label**" <<<"$items" || err "$f 的頁面範本缺「$label」"
  grep -qF -- "$label" <<<"$paste" || err "$b 的頁面章節貼上行沒有「$label」— 與頁面形狀不一致"
done
grep -qF 'upstream as a promise' "$f" || err "$f 沒有說可測的互動細節回上游登記成承諾"
grep -qF 'drawn on its boards' "$f" || err "$f 沒有說純視覺細節畫在 board 上"
grep -qE '^[[:space:]]*- \[[ xX]\]' "$f" && err "$f 含打勾清單行 — 05 不寫驗收清單"
grep -qF 'acceptance checklist in `05` is blocked by the check /setup-skills installs' "$f" || err "$f 沒有說明 05 的打勾清單由 /setup-skills 安裝的檢查擋下"
grep -qF 'heading missing either side is blocked by the check /setup-skills installs' "$f" || err "$f 沒有說明標題標記由 /setup-skills 安裝的檢查擋下"
grep -qF 'orphan and goes red' "$f" && err "$f 仍宣稱「orphan and goes red」"
grep -qF 'cited by ID' "$f" && grep -qF 'never restate' "$f" || err "$f 沒有「承諾只引用 ID、不重述」規則"
grep -qF 'cut-commit' "$f" && grep -qF 'Only touched pages are cleaned' "$f" || err "$f 沒有「只清改到的頁、走獨立 cut-commit」規則"
grep -qF '## Penpot' "$f" || err "$f 的前置條件沒有檢查 CLAUDE.md 的「## Penpot」標題"
grep -qF 'guard-penpot.sh' "$f" || err "$f 丟了 guard-penpot.sh 前置條件"
grep -qF '## Penpot' "$b" || err "$b 沒有把子代理指向 CLAUDE.md 的「## Penpot」"
grep -qF 'docs/agents/domain.md' "$f" || err "$f 沒有指向 docs/agents/domain.md 讀 capability 檔形狀"

echo "[17] implement 只寫進 capability 檔、形狀從 domain.md 讀；to-spec 意思改了就換新 ID"
for f in skills/core/implement/SKILL.md skills/core/implement-spec/SKILL.md skills/core/run-queue/*.md; do
  grep -qF 'consolidated spec section' "$f" && err "$f 仍有「consolidated spec section」退路 — 行為規則只寫進 capability 檔"
done
f=skills/core/implement/SKILL.md
grep -qF 'docs/agents/domain.md' < <(grep -F 'docs/capabilities/<name>.md' "$f") \
  || err "$f 落地行為規則那一行沒有指向 docs/agents/domain.md 讀 capability 檔形狀"
f=skills/core/to-spec/SKILL.md
for part in 'keeps its number' 'test assertion would have to change' 'retired：由 <新 ID> 取代' 'never reissued'; do
  grep -qF -- "$part" "$f" || err "$f 缺少「$part」— Promise IDs 沒區分措辭改動與意思改動"
done

echo "[18] bootstrap-truth：第 4 步照 /setup-skills Section G 安裝檢查、不深連結模板、形狀從 domain.md 讀"
d=skills/draft/bootstrap-truth
f=$d/SKILL.md
for s in 'setup-skills/SKILL.md' 'Section G' "parent of this skill's base directory" 'heading missing either side is blocked by the check /setup-skills installs' 'docs/agents/domain.md'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 第 4 步要從 base directory 上一層讀 setup-skills/SKILL.md 照 Section G 裝檢查，形狀從 domain.md 讀"
done
grep -rqiE 'two-way orphan check|orphans go red|orphan-goes-red' "$d" && err "$d 仍描述雙向孤兒檢查 — 改寫成由 /setup-skills 安裝的檢查擋下"
grep -rqE 'setup-skills/(check-truth-map\.sh|truth-map-check\.yml|CHECKS\.md|capability-shape\.md)' "$d" && err "$d 深連結進 setup-skills 資料夾的模板 — 讀整份 setup-skills/SKILL.md 照做"

echo "[19] 被追蹤的檔案與分支名不含私有名單詞（名單在 repo 外；沒有名單就略過）"
terms_file=${PRIVATE_TERMS_FILE:-$HOME/.claude/private-terms.txt}
# 名單的讀法與 hooks/guard-private-terms.sh 相同，改一邊就改另一邊。
terms=$( [ -r "$terms_file" ] && tr -d '\r' < "$terms_file" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -vE '^(#|$)' )
if [ -z "$terms" ]; then
  ok "略過：沒有名單 $terms_file"
else
  # 換行分隔的單一樣式即多個樣式；不設 LC_ALL=C，Git Bash 的 grep 搭 -iF 會 abort。
  hits=$(git ls-files -z | xargs -0 grep -liF -e "$terms" -- 2>/dev/null)
  [ -n "$hits" ] && err "這些檔案含私有名單詞 — 改寫成一般化的失效模式：$(printf '%s\n' "$hits" | tr '\n' ' ')"
  grep -qiF -e "$terms" < <(git symbolic-ref --short -q HEAD) && err "分支名含私有名單詞 — 換一個一般化的分支名"
fi

echo "[20] 行為測試只住 tests/test-tooling.sh：CI 跑它、check.sh 不呼叫任何測試；PowerShell 測試只在 windows.yml 跑、且它只放 Windows job、不跑 bash"
[ -f tests/test-tooling.sh ] || err "tests/test-tooling.sh 不存在 — [8]、[11]、[25]–[27] 會沒人跑"
grep -qE '^[[:space:]]*-[[:space:]]*run:.*tests/test-tooling\.sh' .github/workflows/check.yml 2>/dev/null \
  || err ".github/workflows/check.yml 沒有呼叫 tests/test-tooling.sh — 行為測試會靜默停跑"
# check.sh 只放靜態不變量：Stop hook 在不變量表面有未提交變更時跑它（見 hooks/HOOKS.md），行為測試會讓它拖到數分鐘
grep -nE '^[[:space:]]*bash (scripts/test-|tests/)' scripts/check.sh | sed 's/^/      /' | grep . \
  && err "scripts/check.sh 呼叫了行為測試（見上）— 搬進 tests/test-tooling.sh"
# 每個 tests/**/test-*.sh 都要被接上：run_test 行、完整路徑行，或由 [8] 迴圈跑的 hook 測試（hooks/<名>.sh 存在）
while IFS= read -r tf; do
  n=$(basename "$tf" .sh)
  grep -qE "^[[:space:]]*run_test $n\$" tests/test-tooling.sh 2>/dev/null && continue
  grep -qF -- "$tf" < <(grep -vE "^[[:space:]]*#" tests/test-tooling.sh 2>/dev/null) && continue
  case $tf in tests/hooks/test-*) [ -f "hooks/${n#test-}.sh" ] && continue ;; esac
  err "tests/test-tooling.sh 沒有呼叫 $tf — 這個測試會沒人跑"
done < <(find tests -name 'test-*.sh' -type f ! -path tests/test-tooling.sh | sort)
# test-tooling.sh 在 Linux 跑，PowerShell 測試只在 Windows 跑：Linux 上的 pwsh 碰不到 Windows 專屬的 API，會誤紅
grep -nE 'pwsh|powershell|\.ps1' tests/test-tooling.sh | grep -vE '^[0-9]+:[[:space:]]*#' | sed 's/^/      /' | grep . \
  && err "tests/test-tooling.sh 跑了 PowerShell（見上）— PowerShell 測試只放 .github/workflows/windows.yml"
# windows.yml 是 PowerShell 測試唯一的家，也是唯一同時有 5.1 與 7 的地方。
# 整個檔只放 Windows job，所以全檔都不准跑 bash；ubuntu job 住 check.yml，不在檢查範圍。
# 輸出「行號:原文」，訊息才點得出是哪一行。
wf=.github/workflows/windows.yml
if [ ! -f "$wf" ]; then
  err "$wf 不存在 — PowerShell 測試會沒人跑，Windows 守門也無從檢查"
else
  win_lines=$(awk '{ print NR ":" $0 }' "$wf")
  # 混進非 Windows 的 job，「全檔不准 bash」就會誤擋它 — 那種 job 該放 check.yml
  not_win=$(printf '%s\n' "$win_lines" | grep -E '^[0-9]+:[[:space:]]*runs-on:' | grep -vE 'runs-on:[[:space:]]*windows-')
  [ -n "$not_win" ] && err "$wf 有不是 Windows 的 job（行號:內容）— 這個檔只放 Windows job，其他系統的 job 放 check.yml：
$(printf '%s\n' "$not_win" | sed 's/^/      /')"
  # shell: bash、單行 run: bash …、以及 run: | 區塊的第一行以 bash 開頭，都算 Windows 上跑 bash
  bash_lines=$(printf '%s\n' "$win_lines" | awk '
    { n = index($0, ":"); line = substr($0, n + 1) }
    line ~ /^[ \t]*#/ { next }
    blk && line ~ /^[ \t]*$/ { next }
    blk { blk = 0; if (line ~ /^[ \t]*bash([ \t]|$)/) print; next }
    line ~ /shell:[ \t]*bash/ { print; next }
    line ~ /run:[ \t]*[|>][-+]?[ \t]*$/ { blk = 1; next }
    line ~ /run:[ \t]*bash([ \t]|$)/ { print }')
  [ -n "$bash_lines" ] && err "$wf 跑了 bash（行號:內容）— 測試與 CI 不跨系統，改用 pwsh：
$(printf '%s\n' "$bash_lines" | sed 's/^/      /')"
  grep -qF 'pwsh -NoProfile -File tests/scripts/test-ops-script-skeleton.ps1' < <(grep -vE '^[0-9]+:[[:space:]]*#' <<< "$win_lines") \
    || err "$wf 沒有跑 tests/scripts/test-ops-script-skeleton.ps1 — PowerShell 骨架會沒人驗證"
fi

echo "[21] README 錨點：README 內部與 repo 內 .md 連進 README.md#… 的連結，都對得到標題"
# 錨點規則仿 github-slugger（GitHub 實際渲染結果已核對）：小寫、刪標點／符號／分隔字元（保留 - 與空白）、空白換 -、重名加 -1、-2…
anchors=$(perl -CSD -ne '
  $fence = !$fence if /^\s*```/; next if $fence;
  next unless s/^#{1,6}[ \t]+//; chomp; s/\r//; s/[ \t]+#*[ \t]*$//;
  $_ = lc; s/(?![- ])(?!\p{Alphabetic})[\p{No}\p{Ps}\p{Pe}\p{Pi}\p{Pf}\p{Po}\p{Pd}\p{S}\p{Cc}\p{Co}\p{Cf}\p{Cn}\p{Z}]//g; s/ /-/g;
  $n = $seen{$_}++; print $n ? "$_-$n\n" : "$_\n";' README.md)
check_anchor() {  # $1 = 出處，$2 = 錨點
  grep -qxF -- "$2" <<< "$anchors" || err "$1 連到 README.md#$2，但 README 沒有這個標題 — 改了標題就同步改連結"
}
while IFS= read -r a; do [ -n "$a" ] && check_anchor README.md "$a"; done \
  < <(grep -oP '\]\(#\K[^)]+' README.md)
while IFS= read -r f; do
  while IFS= read -r link; do
    target=$(realpath -m --relative-to=. "$(dirname "$f")/${link%%#*}")
    [ "$target" = README.md ] && check_anchor "$f" "${link#*#}"
  done < <(grep -oP '\]\(\K[^)#]*README\.md#[^)]+' "$f")
done < <(git ls-files '*.md' | grep -vx README.md)

echo "[22] 圖上的標示與技能一致：虛線 draft ↔ skills/draft/，user／model ↔ frontmatter 的 disable-model-invocation"
for svg in assets/flow.svg assets/toolbox.svg; do
  # 每個 class="box …" 方框，配對緊接其後第一個 class="skill"／"skill-sm" 文字裡的技能名（去掉 <tspan> 後連起來，折行的名稱才完整）；只寫在註記裡、沒有方框的技能不在此列
  while read -r name cls; do
    if   [ -d "skills/draft/$name" ]; then bucket=draft
    elif [ -d "skills/core/$name" ];  then bucket=core
    else continue; fi
    case " $cls " in *" draft "*) drawn=draft ;; *) drawn=core ;; esac
    [ "$drawn" = "$bucket" ] || err "$svg：/$name 畫成 $drawn，但技能在 skills/$bucket/ — 畢業或降級時同步改圖上的 draft class"
    grep -q '^disable-model-invocation:[[:space:]]*true' "skills/$bucket/$name/SKILL.md" && want=user || want=model
    case " $cls " in *" $want "*) ;; *) err "$svg：/$name 的方框不是 $want 卡 — 觸發方式改了就同步改圖上的 user／model class" ;; esac
  done < <(perl -ne '
    $cls = $1 if /class="(box[^"]*)"/;
    if (defined $cls && /class="skill(?:-sm)?">(.*?)<\/text>/) { (my $t = $1) =~ s/<[^>]+>//g; print "$_ $cls\n" for $t =~ m{/([a-z0-9-]+)}g; undef $cls }' "$svg")
  # <desc> 只寫圖例：逐一點名技能的散文沒有檢查跟得上，一出現就擋
  desc=$(perl -0ne 'print $1 if m{<desc>(.*?)</desc>}s' "$svg")
  for n in $core $draft; do
    grep -qwF -- "$n" <<< "$desc" && err "$svg 的 <desc> 點名了 $n — <desc> 只寫圖例，技能的分類看方框的 class"
  done
done

echo "[29] 測試只住頂層 tests/：scripts/、hooks/ 頂層不得有 test-*，ops-script 的規則寫明 tests/<來源資料夾名>/"
# 入口與測試混在同一層，找腳本的人要在一堆 test-* 裡翻；測試一律收進 tests/<來源資料夾名>/
stray=$(find scripts hooks -maxdepth 1 -type f -name 'test-*' 2>/dev/null | sort)
[ -n "$stray" ] && err "這些測試不該在入口資料夾頂層 — 搬進 tests/<來源資料夾名>/：$(printf '%s\n' "$stray" | tr '\n' ' ')"
rule=$(ls skills/*/ops-script/SKILL.md 2>/dev/null | head -1)
{ [ -n "$rule" ] && grep -qF 'tests/<' "$rule"; } \
  || err "ops-script/SKILL.md 沒寫測試放 tests/<來源資料夾名>/ — 目標專案的 scripts/ 會被測試擠滿"

echo "[30] setup-skills 的現行文件分類範本：範本完整、SKILL.md 把它寫進 domain.md、其他技能不重述；domain.md 帶分類與 capability 檔形狀全文"
d=skills/core/setup-skills
# 分類範本：唯一的家在 setup-skills，其他技能只能行內點名（PR-DOCS-01、02、04、14）
tpl=$d/docs-classification.md
marker='現行文件不寫票號、議題編號、工作日期、遷移紀錄與教訓，也不寫「曾經 X 後改 Y」這類改動前後的敘述。'
if [ ! -f "$tpl" ]; then
  err "$tpl 不存在 — 現行文件的分類沒有家"
else
  for part in '## 現行文件與歷史文件' '現行文件' '歷史文件' 'git 歷史' '`日期：`' '承諾 ID' '產品版本號' "$marker"; do
    grep -qF -- "$part" "$tpl" || err "$tpl 缺少「$part」— 分類範本不完整"
  done
fi
grep -F 'docs-classification.md' "$d/SKILL.md" | grep -F 'docs/agents/domain.md' >/dev/null   || err "$d/SKILL.md 沒有在同一行把 docs-classification.md 寫進 docs/agents/domain.md — 分類沒人會裝"
# 其他技能只能行內點名：標題行、標記句、深連結都算重述
for f in $( { grep -rlE '^#+ +現行文件與歷史文件' skills/core skills/draft
              grep -rlF -- "$marker" skills/core skills/draft
              grep -rlF 'docs-classification.md' skills/core skills/draft; } 2>/dev/null | sort -u ); do
  case $f in "$d"/*) ;; *) err "$f 重述了現行文件分類 — 分類只住 $tpl，這裡只能行內點名" ;; esac
done
# 本 repo 的 domain.md 帶有範本全文（去掉 CR 再比，不經 printf/echo 轉換）
if [ -f "$tpl" ]; then
  a=$(tr -d '\r' < "$tpl"); b=$(tr -d '\r' < docs/agents/domain.md 2>/dev/null)
  [[ $b == *"$a"* ]] || err "docs/agents/domain.md 沒有帶 $tpl 的全文 — 本 repo 也要原封不動裝上"
fi
# 同樣帶 capability 檔形狀全文（[14] 守形狀本身，這裡守本 repo 的複本）
cap=$d/capability-shape.md
if [ -f "$cap" ]; then
  a=$(tr -d '\r' < "$cap"); b=$(tr -d '\r' < docs/agents/domain.md 2>/dev/null)
  [[ $b == *"$a"* ]] || err "docs/agents/domain.md 沒有帶 $cap 的全文 — 本 repo 也要原封不動裝上"
fi

echo "[33] git-merge 的模型觸發例外：只提交合併 commit、不推送、可退出、在預設分支拒跑"
f=skills/core/git-merge/SKILL.md
if [ ! -f "$f" ]; then
  err "$f 不存在 — CLAUDE.md 的合併 commit 例外指向它"
else
  # 例外只准本機合併 commit：任何 push 字樣都算放寬
  grep -qE 'git push|Bash\(git push' "$f" && err "$f 出現 git push — 例外只准本機合併 commit，推送歸 /git-pr"
  grep -qF 'git merge --abort' "$f" || err "$f 缺少 git merge --abort — 解不了的衝突要能退回合併前"
  grep -qF 'git commit -F' "$f"     || err "$f 缺少 git commit -F — 合併 commit 要逐條記下解法"
  grep -qE 'main.*master|master.*main' "$f" || err "$f 沒寫在 main／master 拒跑 — 乾淨合併的 commit 由 git merge 自寫，guard-git 看不到"
fi

echo "[34] audit-truth：比對規則只住 CARDING.md、比對表四種結果、只在暫存區、依對照來源合併、ADR 擁有自己決定的數值、架構合訂本擁有契約、前端合訂本擁有路由表與樣式 token、比對表由腳本檢查、先查所有分支的舊裁決、沒指定範圍先報用量、兩個來源就是矛盾、列出所有位置、報告寫明掃到哪；快取獨立一節、一份文件一題刪／留；bootstrap-truth 只取矛盾、不寫死路徑"
d=skills/draft/audit-truth
f=$d/SKILL.md
c=$d/CARDING.md
b=skills/draft/bootstrap-truth/SKILL.md
for s in '文件快取資訊' 'section of its own' 'One question per document' 'names exceptions by number' "each item's recommendation" '刪／留' 'derivable fragment' 'one ticket per document' 'never rewrites the documents it audits'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 快取經問卷刪／留後開票，稽核不改自己的對象（PR-TRUTH-21、31）"
done
grep -qE '^description:.*快取' "$f" || err "$f 的 description 沒提快取 — 觸發面要跟著擴大的範圍走"
for s in 'Before any dispatch, report' 'the document count, their total size' 'the estimated tokens' "becomes this run's scope" 'a run dispatched by another skill' 'then wait' 'documents to scan twice' 'goes straight to step 2' 'scanned once unless the user asked for two' 'nothing from the first' 'one row in the merged table' 'keeps every counterpart' 'the documents scanned twice'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 沒指定範圍先報用量再等使用者選；掃兩次要使用者選、第二次獨立（PR-TRUTH-35、36）"
done
for s in 'evidence form, every location the scan found' 'the Done when names every location' '**Context** carries every location' 'already a location in a contradiction' 'every match is a copy' 'sort rule in `CARDING.md`' 'One pass does not prove' 'every `Unchecked` row' '[`CARDING.md`](CARDING.md)' 'reads `CARDING.md` itself'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 問卷與票涵蓋所有位置、報告寫明掃到哪、子代理直接讀比對規則（PR-TRUTH-26～28）"
done
for s in 'git log --all --grep=Adjudicated`' 'git log --all --grep=Adjudicated -- <file>`' 'before any dispatch' "only an \`Adjudicated 留\` in \`HEAD\`'s history" "with a prior \`Adjudicated 留\` in \`HEAD\`'s history"; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 退出主線的裁決要在派工前告訴使用者，且只當依據（PR-TRUTH-38）"
done
for s in 'the Done when of any open ticket' 'with or without the word drift'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 未關閉的票已涵蓋的就是已立案（PR-TRUTH-39）"
done
[ -f $d/check-table.py ] || err "$d/check-table.py 不存在 — CARDING.md 叫子代理跑它（PR-TRUTH-44）"
grep -qF 'run `check-table.py` on each returned table' "$f" || err "$f 合併前沒有檢查比對表（PR-TRUTH-44）"
grep -qF 'tokens per sub-agent' "$f" || err "$f 的成本沒有按子代理數估 — 用量跟子代理數走，不跟文件大小走（PR-TRUTH-35）"
for s in '程式碼對 questions go last' '以 <source A> 為準／以 <source B> 為準／都錯／不確定' '以 <source> 為準: every location'; do
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 要動腦的題目排前面；兩邊都是文件時選以哪份為準（PR-TRUTH-40、41）"
done
if [ ! -f "$c" ]; then
  err "$c 不存在 — 比對規則沒有家，子代理只能靠轉述（PR-TRUTH-28）"
else
  for s in 'claim, verbatim | counterpart path' 'the symbol, setting, or promise ID' 'never the file alone' 'sort by counterpart anchor' 'say different things about one fact' 'once they survive refutation'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 依對照來源合併，細到符號或承諾編號（PR-TRUTH-32、34）"
  done
  for s in 'ABSENT' '比對表' 'at least one row' 'scratchpad' 'records no verdict' 'Two nameable sources' 'used to be'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 比對表的結果、完成條件、位置與備註界線（PR-TRUTH-19、24、25、30、32）"
  done
  for s in 'including the values it decides' 'An ADR that restates another ADR or a capability file holds a copy'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— ADR 自己決定的數值是正本，重述別份的才是副本（PR-TRUTH-33）"
  done
  for s in "A contract's owner is the architecture volume" 'endpoints, commands, events, payload shapes and function signatures' 'version numbers and restated promise text are copies'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 契約的正本是架構合訂本，否則稽核會刪掉 to-architecture 寫的東西（PR-TRUTH-37）"
  done
  for s in "frontend volume" 'its routes table and style tokens'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 路由表與樣式 token 的正本是前端合訂本，否則稽核會刪掉 frontend-spec 寫的東西（PR-TRUTH-43）"
  done
  for s in '[`check-table.py`](check-table.py)' '--repo <repo root> --sort' 'until it exits 0'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 格式、引文與排序交給腳本，不靠自律（PR-TRUTH-44）"
  done
  grep -qF 'A contradiction in a document outside the assignment' "$c" || err "$c 沒限定範圍外只記矛盾 — 別人負責的文件會重複記（PR-TRUTH-45）"
  for s in 'one table, four cells per row' 'stays one row'; do
    grep -qF -- "$s" "$c" || err "$c 缺少「$s」— 格式不一，合併時會漏列（PR-TRUTH-42）"
  done
  # 錨定定義行：結果名稱在別處也會出現，只找名稱守不住定義
  for r in Divergent Equal Holds Unchecked; do
    grep -qE "^- \*\*$r\*\* — " "$c" || err "$c 沒有定義結果 $r（PR-TRUTH-32）"
  done
fi
grep -qi 'topic key' "$f" "$c" && err "audit-truth 又用主題鍵合併 — 各子代理各取各的名字，對不起來（PR-TRUTH-32、34）"
# 結果的定義寫兩份就會各自漂移
grep -qE '^- \*\*(Divergent|Equal|Holds|Unchecked)\*\*' "$f" && err "$f 又定義了比對結果 — 定義只住 CARDING.md（PR-TRUTH-28）"
grep -qF 'keeps only the contradiction material' "$b" || err "$b 缺少「keeps only the contradiction material」— 快取由本技能的瘦身處理（PR-TRUTH-22）"
grep -qF 'read `audit-truth/SKILL.md` in the parent of this skill' "$b" || err "$b 沒有從上一層讀 audit-truth/SKILL.md（PR-TRUTH-29）"
for s in 'save what the document itself owns' 'stays where it is: a contract in the architecture volume, the routes table and style tokens in the frontend volume, a value its ADR decided'; do
  grep -qF -- "$s" "$b" || err "$b 缺少「$s」— 瘦身會刪掉文件自己擁有的事實（PR-TRUTH-46）"
done
for pair in 'to-architecture:save the contracts this volume owns: endpoints, commands, events, payload shapes and function signatures' 'frontend-spec:save the routes table and style tokens this volume owns'; do
  s=${pair#*:} o=skills/core/${pair%%:*}/SKILL.md
  grep -qF -- "$s" "$o" || err "$o 缺少「$s」— 清章節時會刪掉合訂本自己擁有的事實（PR-TRUTH-47）"
done
grep -qF 'skills/draft/' "$b" && err "$b 寫死 skills/draft/ — 目標專案裡沒有這個路徑（PR-TRUTH-29）"

echo "[35] git-commit 是模型觸發的本機提交：不推送、訊息走 -F、在 main／master 先開分支；各技能用 Skill tool 載入它"
f=skills/core/git-commit/SKILL.md
if [ ! -f "$f" ]; then
  err "$f 不存在 — CLAUDE.md 的模型觸發提交通則指向它"
else
  # 模型自己觸發的 commit 只准停在本機：推送歸 /git-pr
  grep -qF 'git push' "$f" && err "$f 出現 git push — 模型觸發的提交只到本機，推送歸 /git-pr"
  grep -q '^disable-model-invocation:' "$f" && err "$f 帶 disable-model-invocation — git-commit 是模型觸發，其他技能要能用 Skill tool 載入它"
  grep -qF 'git commit -F' "$f" || err "$f 缺少 git commit -F — 訊息一律寫檔再傳"
  grep -qF 'git switch -c' "$f" || err "$f 缺少 git switch -c — 在 main／master 要先開分支，只剩 release 例外那句提到 main 不算"
fi
# 舊寫法：讀兄弟檔案代替載入、把提交留給使用者 — 都是使用者觸發時代的殘留
# 「under the /git-commit rules」是順帶散文，不是載入步驟 — 會被跳過
stale=$(grep -rlE 'git-commit/SKILL\.md|git-commit.*read its `SKILL|user.s move[^.]*git-commit|(under|following|by) the `/git-commit` rules' skills/core skills/draft 2>/dev/null)
for s in $stale; do err "$s 還用舊寫法 — 改成「Load the \`/git-commit\` skill via the Skill tool — mandatory」"; done

echo "[36] README 條目的 ⚡ ↔ frontmatter 沒有 disable-model-invocation（模型觸發）"
while IFS= read -r line; do
  path=$(printf '%s\n' "$line" | sed -nE 's#^- \*\*\[[^]]+\]\(\./(skills/[^/]+/[^/]+/SKILL\.md)\)\*\*.*#\1#p')
  [ -n "$path" ] && [ -f "$path" ] || continue
  grep -q '^disable-model-invocation:[[:space:]]*true' "$path" && want=user || want=model
  case "$line" in *'** ⚡ '*) got=model ;; *) got=user ;; esac
  [ "$want" = "$got" ] || err "README.md 的 $path 條目標成 $got，frontmatter 是 $want — ⚡ 告訴讀者代理會不會自己叫用它"
done < <(grep -E '^- \*\*\[' README.md)

echo "[37] 議題分流範本：範本帶票一律本機與交付段、SKILL.md 把它寫進 issue-tracker.md、其他技能不重述、舊的同一邊規則不殘留；to-spec 宣告 remote 與 acceptance"
d=skills/core/setup-skills
tpl=$d/issue-routing.md
# 標記句：範本的兩條承重規則（ADR 0007）
markers=('**票**：一律放本機議題' '### 交付段')
if [ ! -f "$tpl" ]; then
  err "$tpl 不存在 — 分流判準沒有家，目標專案的 issue-tracker.md 只能靠模型自己編"
else
  for m in "${markers[@]}"; do grep -qF -- "$m" "$tpl" || err "$tpl 缺少「$m」— 範本漏了 ADR 0007 的規則"; done
  a=$(tr -d '\r' < "$tpl"); b=$(tr -d '\r' < docs/agents/issue-tracker.md 2>/dev/null)
  [[ $b == *"$a"* ]] || err "docs/agents/issue-tracker.md 沒有帶 $tpl 的全文 — 本 repo 也要原封不動裝上"
fi
grep -F 'issue-routing.md' "$d/SKILL.md" | grep -F 'docs/agents/issue-tracker.md' >/dev/null \
  || err "$d/SKILL.md 沒有在同一行把 issue-routing.md 寫進 docs/agents/issue-tracker.md — 範本沒人會裝"
for m in "${markers[@]}"; do
  for f in $(grep -rlF -- "$m" skills/core skills/draft 2>/dev/null); do
    case $f in "$d"/*) ;; *) err "$f 重述了分流判準（「$m」）— 判準只住 $tpl，技能只指向 docs/agents/issue-tracker.md" ;; esac
  done
done
# 舊規則：規格與票同一邊、run-queue 不碰遠端規格（ADR 0007 作廢）
for s in 'they share one side' 'stay on the same side' 'tickets go remote' 'Remote specs are not this flow' '規格與它的票永遠同一邊'; do
  for f in $(grep -rlF -- "$s" skills/core skills/draft docs/agents docs/capabilities GLOSSARY.md 2>/dev/null); do
    err "$f 還有「$s」— ADR 0007 已改成票一律本機、遠端規格切交付段"
  done
done
grep -qF 'acceptance' < <(grep -E '^argument-hint:' skills/core/to-spec/SKILL.md | grep -F 'remote') \
  || err "skills/core/to-spec/SKILL.md 的 argument-hint 沒有宣告 remote 與 acceptance"

echo "[38] setup-skills 的退役清單：retired.md 欄位齊、列名的來源已不在資料夾、SKILL.md 引用它、check.yml 以 base.sha 跑 check-retired.sh（[39] 是它的行為測試）"
d=skills/core/setup-skills
list=$d/retired.md
if [ ! -f "$list" ]; then
  err "$list 不存在 — 上游刪掉的範本在下游成了殘骸，/setup-skills 沒有清單可找"
else
  grep -qE '^\| *類型 *\| *目標 *\| *來源 *\| *起始版本 *\| *處理 *\|' "$list" \
    || err "$list 缺少表頭「| 類型 | 目標 | 來源 | 起始版本 | 處理 |」— check-retired.sh 讀第 3 欄"
  # 第 3 欄（來源）：略過表頭、分隔列與 —
  for s in $(awk -F'|' 'NF > 5 { gsub(/[` ]/, "", $4); print $4 }' "$list" | grep -vxE '來源|-+|—'); do
    [ -e "$d/$s" ] && err "$list 說 $s 已退役，它卻還在 $d/ — 一邊複製進下游、一邊叫下游刪掉"
  done
fi
grep -qF 'retired.md' "$d/SKILL.md" || err "$d/SKILL.md 沒有提到 retired.md — 清單沒人會讀"
grep -q 'check-retired\.sh' .github/workflows/check.yml && grep -q 'base\.sha' .github/workflows/check.yml \
  && grep -q 'fetch-depth: 0' .github/workflows/check.yml \
  && grep -qF "github.event_name == 'pull_request'" .github/workflows/check.yml \
  || err ".github/workflows/check.yml 沒有以 base.sha、fetch-depth: 0 呼叫 scripts/check-retired.sh — 刪範本不記清單沒人擋"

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
echo "[41] 未成立的詞跟著實作落地：domain-modeling 只 inline 寫已成立的詞；grill-with-docs 分已成立／未成立、有暫存走 /to-spec、執行下一步即確認；to-spec 有 ## Terms；implement 寫入 GLOSSARY；刪規格前三處查詞條"
# 標記句只擋被刪或改掉，語意靠 review
d=skills/core
for pair in \
  "grill-with-docs:already true in the current code" \
  "grill-with-docs:anything pending → \`/to-spec\`" \
  "grill-with-docs:running the next hop is the confirmation" \
  "domain-modeling:already true in the current code" \
  "domain-modeling:waits in the spec's \`## Terms\`" \
  "to-spec:## Terms" \
  "implement:this ticket made true into \`GLOSSARY.md\`" \
  "implement:\`## Terms\` entry already sits in \`GLOSSARY.md\`" \
  "implement-spec:\`## Terms\` entry already sits in \`GLOSSARY.md\`" \
  "run-queue:\`## Terms\` entry already sits in \`GLOSSARY.md\`"; do
  f=$d/${pair%%:*}/SKILL.md s=${pair#*:}
  grep -qF -- "$s" "$f" || err "$f 缺少「$s」— 未成立的詞會只留在對話裡，或提早寫進 GLOSSARY"
done
grep -qF '[41]' CLAUDE.md || err "CLAUDE.md 沒有引用 [41] — 檢查細節的指路缺一號"

echo "[43] 開了 pipefail 的腳本不把輸出管線接到 grep -q：grep 一找到就結束，上游收到 SIGPIPE，整條會隨機被當成沒找到"
# 改用 here-string 或 grep -q … < <(指令)；換成 >/dev/null 沒用，GNU grep 照樣提早結束
while IFS= read -r s; do
  grep -qE '^[[:space:]]*set -[a-z]*o pipefail' "$s" || continue
  hits=$(grep -nE '\|[[:space:]]*grep[[:space:]]+(-[^[:space:]]+[[:space:]]+)*-[a-zA-Z]*q' "$s" | grep -vE '^[0-9]+:[[:space:]]*#')
  [ -z "$hits" ] || err "$s 把管線接到 grep -q（行號:內容）：
$(printf '%s\n' "$hits" | sed 's/^/      /')"
done < <(git ls-files '*.sh')

echo
if [ $fail -eq 0 ]; then echo "全部通過。"; else echo "檢查未通過，見上列 ✗。"; fi
exit $fail
