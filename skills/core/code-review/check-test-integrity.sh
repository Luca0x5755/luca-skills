#!/usr/bin/env bash
# check-test-integrity.sh <base> [<head>] — 只報告的檢查：這段分支有沒有把測試改弱？
# 對 <base>..<head>（head 預設 HEAD）的每個非 merge commit 各看一次：整段一起看時，
# 一個檔的淨增會蓋掉另一個檔被刪的斷言。有發現的 commit 先印一行 COMMIT，下面一個發現一行：
#   COMMIT<TAB><sha7><TAB><commit 標題>
#   <類別><TAB><檔案>:<行><TAB><嚴重度>: <證據>
# A 測試檔被刪或改名離開測試路徑     B 既有測試檔的斷言行淨減（最高 med）
# C 同一段裡嚴格斷言換成寬鬆斷言     D 測試裡新增 skip／only／xfail
# E 正式碼為測試環境或測試字面值開特例  F 測試和同名原始碼一起改（info，只供參考）
# 嚴重度 high｜med｜low｜info；行號是 head 那一側，0 表示整個檔案。
# 最後一行：SUMMARY<TAB><範圍><TAB>commits=… A=… B=… C=… D=… E=… F=… high=… must-explain=… unchecked=…
# must-explain 只算 A、D 的 high：測試被刪掉或被無條件跳過，而受測的正式碼還在。
# unchecked 是測試路徑下有變更、但語言不支援（如 .ps1、.rb、.cs）的程式檔數：沒檢查，不是沒發現。
# 永遠 exit 0，只報告、不擋。缺 git、ref 解不開、awk 失敗：印 SKIP 行，仍 exit 0。
# 依賴：bash、git、awk（POSIX；mawk 可）、grep、sed。
set -u
base=${1:-}; head=${2:-HEAD}
say() { printf '%s\t%s\t%s\n' "$1" "$2" "$3"; }
[ -n "$base" ] || { say SKIP - "usage: check-test-integrity.sh <base> [<head>]"; exit 0; }
command -v git >/dev/null 2>&1 || { say SKIP - "git not found — check off duty"; exit 0; }
rmb=$(git merge-base "$base" "$head" 2>/dev/null) || { say SKIP - "no merge-base for $base...$head — check off duty"; exit 0; }
commits=$(git rev-list --reverse --no-merges "$rmb..$head" 2>/dev/null) || { say SKIP - "git rev-list failed — check off duty"; exit 0; }
top=$(git rev-parse --show-toplevel 2>/dev/null) && [ -n "$top" ] && cd "$top"   # git grep 與 pathspec 只看目前目錄以下
tmp=$(mktemp -d 2>/dev/null) || { say SKIP - "mktemp failed — check off duty"; exit 0; }
trap 'rm -rf "$tmp"' EXIT

# 哪些路徑算測試；awk 與下面 E 的第二段共用。
TRE='(^|/)(tests?|__tests__|specs?|e2e|integration_tests)/|(^|/)test_[^/]*\.py$|(^|/)tests\.py$|_test\.(py|go|sh)$|\.(test|spec)\.[cm]?[jt]sx?$|(^|/)conftest\.py$|Tests?\.(java|kt)$|TestCase\.(java|kt)$|(^|/)src/(test|androidTest)/|\.bats$|(^|/)test[-_][^/]*\.sh$'
XRE='(^|/)(testdata|fixtures?|__snapshots__|__fixtures__|node_modules|vendor)/'
# 測試路徑下、但下面看不懂的語言：只數檔數，不能讓沒檢查看起來像沒發現。
UTR='(^|/)([Tt]ests?|__tests__|[Ss]pecs?|e2e|integration_tests|[^/]*\.Tests?)/|(^|/)test[-_.][^/]*$|[-_.]([Tt]ests?|[Ss]pec)\.[^./]*$|Tests?\.[^./]*$'
UXT='\.(ps1|psm1|bash|zsh|ksh|fish|bat|cmd|vue|svelte|astro|coffee|feature|robot|rb|cs|fsx?|vb|php|swift|scala|groovy|dart|exs?|erl|clj[sc]?|mli?|elm|rkt|scm|el|sol|sql|hs|lua|pl|r|jl|zig|nim|c|cc|cpp|cxx|h|hpp|m|mm)$'
CFG='(^|/)(jest|vitest|karma|playwright|cypress|babel|webpack|rollup|vite|tsup|eslint)\.config|(^|/)setupTests|(^|/)\.github/'

# 測試的名稱：Go／Python 函式、JS 的 it／test 標題。names 從 stdin 取出，一行一個。
NRE='^func (Test|Benchmark|Fuzz)[A-Za-z0-9_]+|^[[:space:]]*(async )?def test[A-Za-z0-9_]*|(^|[^[:alnum:]_.])(it|test)(\.[a-z]+)*\(("[^"]*"|'"'[^']*'"'|`[^`]*`)'
names() { grep -oE "$NRE" | sed -E "s/^func //; s/^[[:space:]]*(async )?def //; s/^[^[:alnum:]_.]?(it|test)(\.[a-z]+)*\(//; s/^[\"'\`](.*)[\"'\`]\$/\1/"; }

# scan <parent> <commit>：看一個 commit 的 diff，印出它的發現。
scan() {
  local mb=$1 head=$2; rm -f "$tmp/now"
  git -c core.quotepath=false diff --no-color --no-ext-diff --no-textconv --src-prefix=a/ --dst-prefix=b/ -M -U3 "$mb" "$head" > "$tmp/diff" 2>/dev/null || { say SKIP - "git diff failed at ${head:0:7} — check off duty"; return; }

  # Rust 的單元測試寫在同一檔：第一個頂格 #[cfg(test)]（測試模組）以後的行算測試區。
  git -c core.quotepath=false diff --name-only -M "$mb" "$head" -- '*.rs' 2>/dev/null | while IFS= read -r f; do
    n=$(git show "$head:$f" 2>/dev/null | grep -n -m1 '^#\[cfg(test)\]' | cut -d: -f1)
    o=$(git show "$mb:$f" 2>/dev/null | grep -n -m1 '^#\[cfg(test)\]' | cut -d: -f1)
    printf '%s\t%s\t%s\n' "$f" "${n:-0}" "${o:-0}"
  done > "$tmp/rs"

  : > "$tmp/tree"   # head 的檔案清單：有刪檔才需要，用來看受測的原始碼還在不在
  grep -q '^deleted file mode' "$tmp/diff" && git -c core.quotepath=false ls-tree -r --name-only "$head" > "$tmp/tree" 2>/dev/null

  # regex 走 ENVIRON，不用 -v：-v 會處理跳脫，gawk 把 \. 變成 .，latest.ts 就成了測試檔。
  TRE="$TRE" XRE="$XRE" CFG="$CFG" awk -F"\t" -v RSF="$tmp/rs" -v TREE="$tmp/tree" '
  BEGIN { TRE=ENVIRON["TRE"]; XRE=ENVIRON["XRE"]; CFG=ENVIRON["CFG"] }
  function lang(p){ if(p~/\.py$/)return "py"; if(p~/\.([cm]?[jt]sx?)$/)return "js"; if(p~/\.go$/)return "go"
    if(p~/\.rs$/)return "rs"; if(p~/\.(java|kt|kts)$/)return "jv"; if(p~/\.(sh|bats)$/)return "sh"; return "" }
  function istest(p){ return lang(p)!="" && p~TRE && p!~XRE }
  function cut(s){ gsub(/\t/," ",s); sub(/^[ ]+/,"",s); return length(s)>90 ? substr(s,1,87) "..." : s }
  function out(c,loc,ev){ printf "%s\t%s\t%s\n", c, loc, ev }
  function comment(s,l){ return (l=="py"||l=="sh") ? s~/^[ \t]*#/ : s~/^[ \t]*(\/\/|\/\*|\*)/ }
  function isassert(s,l){ if(comment(s,l)) return 0
    if(l=="py") return s~/(^|[^[:alnum:]_.])assert[ (]|\.assert[A-Za-z_]*\(|pytest\.(raises|warns)\(|\.fail\(/
    if(l=="js") return (s~/(^|[^[:alnum:]_.])(expect|assert)(\.[A-Za-z]+)*\(/ && s!~/(^|[^.])expect\.(any|anything|string[A-Z]|object[A-Z]|array[A-Z]|closeTo)[^;]*$/ && s!~/(^|[^[:alnum:]_.])expect\(/) || s~/(^|[^[:alnum:]_.])expect\(|^[ \t]*\.expect\(|(^|[^[:alnum:]_.])expect[ \t]*$|\.should[.(]|(^|[^[:alnum:]_])t\.(is|not|deepEqual|true|false|throws|equal|same|ok|match)\(/
    if(l=="go") return s~/(^|[^[:alnum:]_])[tb]\.(Error|Errorf|Fatal|Fatalf|Fail|FailNow)\(|(^|[^[:alnum:]_])(require|assert|is|qt)\.[A-Z][A-Za-z]*\(/
    if(l=="rs") return s~/(^|[^[:alnum:]_])([a-z_]*assert[a-z_]*|eqnice[a-z_]*|[a-z_]+_eq)!/
    if(l=="jv") return s~/(^|[^[:alnum:]_.])(assert[A-Z][A-Za-z]*|assertThat|fail|verify)\(|(^|[^[:alnum:]_])assert[ (]|[. ]should[A-Z][A-Za-z]*/
    if(l=="sh") return s~/^[ \t]*\[\[? |(^|[^[:alnum:]_])(assert|refute)[A-Za-z_]*|\|\|[ \t]*(fail|err|die)([^[:alnum:]_]|$)/
    return 0 }
  # C 要判斷嚴格度：S＝比對確切值，W＝只看真假、存在、範圍或包含，""＝看不出來（跨行、Go 的 t.Error）。
  function cls(s,l,a){ if(!a && !(l=="js" && s~/^[ \t]*\)?\.(not\.|resolves\.|rejects\.)*to[A-Z]/)) return ""
    if(l=="js" && s~/^[ \t]*\.expect\(/) return s~/^[ \t]*\.expect\([ \t]*[0-9"\047]/ ? "S" : ""
    if(s~/([(\[{,\\]|=>)[ \t]*$/ || (l=="go" && s~/[tb]\.(Error|Fatal|Fail)/)) return ""
    if(s~/expect\.(any|anything|string[A-Z][a-z]*|objectContaining|arrayContaining)|mock\.ANY|(^|[^[:alnum:]_])ANY([^[:alnum:]_]|$)|raises\((Base)?Exception[),]/) return "W"
    if(s~/(==|!=| is|toBe\(|toEqual\(|,)[ \t]*(\[\]|\{\}|True|False|true|false)[ \t]*\)?[ \t;,]*$|\.not\.|Equal\(t, (true|false),|(assert|require)\.(True|False|NotNil|NotEmpty|NotEqual|NotZero|Contains|Greater|Less|InDelta|InEpsilon|Regexp|Subset)/) return "W"
    if((s~/ is [A-Za-z_]/ && s!~/ is not /) || s~/(assert|require)\.(Empty|Zero|NoError|ErrorIs|ErrorContains)\(/ || s~/assert(Equal|Equals|Same|ListEqual|DictEqual|CountEqual|TupleEqual|SetEqual|MultiLineEqual|NotEqual|RaisesRegex|Raises|ArrayEquals|IterableEquals|LinesMatch|IsNone)|pytest\.raises\(|toBe\(|toEqual\(|toStrictEqual\(|toMatchObject\(|toHaveLength\(|toMatch(InlineSnapshot|Snapshot)?\(|toHaveBeenCalled(With|Times)\(|toBe(Null|Undefined|NaN)\(|toThrow(Error)?\([^)]|(assert|require|is|qt)\.(Equal|Equalf|EqualValues|EqualError|Exactly|JSONEq|YAMLEq|ElementsMatch|Len|Nil|Same)\(|isEqualTo|containsExactly|[Dd]eepEqual|[Ss]trictEqual|\.equals?\(|\.eql\(|shouldBe|_eq!|_ne!|eqnice|(^|[^[:alnum:]_])assert[ (][^#]*(==|!=)|assert!\([^;]*(==|!=)/) return "S"
    return "W" }
  function testdef(s,l){ if(comment(s,l)) return 0
    if(l=="py") return s~/^[ \t]*(async[ \t]+)?def[ \t]+test/
    if(l=="js") return s~/(^|[^[:alnum:]_.])(it|test)(\.each[^(]*)?\(/
    if(l=="go") return s~/^func[ \t]+(Test|Fuzz)/
    if(l=="rs") return s~/#\[([a-z_]+::)?test/
    if(l=="jv") return s~/@(Test|ParameterizedTest)/
    if(l=="sh") return s~/^@test|^[ \t]*test_[A-Za-z0-9_]*[ \t]*\(\)/
    return 0 }
  function skip(s,l){ if(comment(s,l)) return 0
    if(l=="py") return s~/pytest\.mark\.(skip|xfail)|pytest\.(skip|xfail|importorskip)\(|unittest\.skip|@skip(If|Unless)?|\.skipTest\(|expectedFailure/
    if(l=="js") return s~/(^|[^[:alnum:]_.])(it|describe|test|context|suite|bench)(\.concurrent)?\.(skip|only|todo|fixme|skipIf)|(^|[^[:alnum:]_.])[xf](it|describe|test|context)\(/
    if(l=="go") return s~/\.Skip(f|Now)?\(/
    if(l=="rs") return s~/#\[ignore/
    if(l=="jv") return s~/@(Disabled|Ignore)|[Aa]ssum(e|ptions)[A-Za-z.]*\(/
    if(l=="sh") return s~/^[ \t]*skip([ \t]|$)/
    return 0 }
  # 字串與行尾註解先拿掉：reason 怎麼寫都不能讓無條件的 skip 變成有條件。
  function bare(s){ gsub(/"[^"]*"|\047[^\047]*\047/,"",s); sub(/[ \t](#|\/\/)[ \t].*$/,"",s); return s }
  function cond(s,prev,l){ if(comment(prev,l)) prev=""; s=bare(s); prev=bare(prev); return s~/skipif|skipIf|skipUnless|importorskip|[Aa]ssum|\.runIf|\?[^:]*:|^[ \t]*:|(skip|xfail)\([^"\047=]*(==|!=|<|>| not | is )/ || prev~/\?[ \t]*[A-Za-z.]*[ \t]*$|^[ \t]*(if|else|case|switch)[^[:alnum:]_]|^[ \t]*}[ \t]*else/ }
  function stem(p, b){ b=p; sub(/.*\//,"",b); sub(/\.[^.]*$/,"",b); sub(/\.(test|spec)$/,"",b); sub(/^test[-_]/,"",b)
    sub(/_(test|spec)$/,"",b); sub(/(Tests?|TestCase)$/,"",b); return tolower(b) }
  function low(p){ return p~/(^|\/)(examples?|docs?|playground|bench(marks?)?|scripts?)\// }
  function generic(k){ return length(k)<3 || k~/^(index|main|mod|lib|init|__init__|utils?|helpers?|common|types?|config)$/ }
  function flush(){ if(bsr>bsa && bwa>bwr) out("C", P ":" cln, "med: strict->weak in one hunk: \"" crm "\" -> \"" cad "\"")
    bsr=bsa=bwr=bwa=0; crm=cad="" }
  function begin(){ start=0; OP=P; if(!DEL) P=NP; if(RF!=""){ OP=RF; P=RTO }; L=lang(P); T=istest(DEL?OP:P)
    if(RF!="" && istest(RF)) out("A", RTO ":0", istest(RTO) ? "low: test renamed " RF " -> " RTO " (" SIM ")" : "high: test file renamed away from test path: " RF " -> " RTO) }
  function endfile(  k,n,d){ if(P=="") return; if(start) begin(); flush()
    if(T||RG){ TA+=na; TR+=nr }
    if((T||RG) && !DEL && na<nr){ nb++; bloc[nb]=P ":" bln; bev[nb]="net assertion lines " (na-nr) " (removed " nr ", added " na ")" (tr>ta ? "; test cases " (ta-tr) : "") "; first removed: \"" brm "\"" }
    if(DEL && istest(P)){ delt[P]=1; delmsg[P]=nr " assertion lines, " tr " test cases"; if(!nr && !tr) dsup[P]=1 }
    for(k=1;k<=nsk;k++){ d = skc[k] ? "low: conditional " : skadd>skrem ? "high: " : "low: marker count unchanged (moved?) "
      out("D", skl[k], d "skip/focus marker added: \"" skt[k] "\"") }
    if(T && !DEL) tf[P]=1; if(!T && L!="" && P!~CFG){ pf[P]=1; if(DEL) pdel[stem(P)]=1 }
    P=""; nsk=0 }
  FILENAME==TREE { if(lang($0)!="" && !istest($0)) alive[stem($0)]=1; next }
  FILENAME==RSF { rsn[$1]=$2; rso[$1]=$3; next }
  /^diff --git /{ endfile(); inh=0; DEL=0; RF=RTO=SIM=""; P=substr($0,14); P=NP=substr(P,1,(length(P)-3)/2)   # 沒改名時兩側同名；改名看 rename 行
    L=""; T=RG=0; na=nr=ta=tr=skadd=skrem=0; bln=0; brm=""; start=1; next }
  !inh && /^deleted file mode/ { DEL=1; next }
  !inh && /^similarity index/ { SIM=$0; sub(/.* /,"",SIM); next }
  !inh && /^rename from / { RF=substr($0,13); next }
  !inh && /^rename to / { RTO=substr($0,11); next }
  !inh && /^(---|\+\+\+) / { next }
  /^@@ / { flush(); if(start) begin()
    h=$0; sub(/^@@ -/,"",h); split(h,x,/[ ,+]+/); on=x[1]+0; h=$0; sub(/^@@ -[^+]*\+/,"",h); split(h,y,/[ ,@]/); nn=y[1]+0; inh=1; next }
  inh && /^[-+ ]/ { c=substr($0,1,1); s=substr($0,2)
    if(c==" "){ flush(); on++; nn++; prev=s; next }
    reg = T || (L=="rs" && (c=="+" ? (rsn[P]>0 && nn>=rsn[P]) : (rso[OP]>0 && on>=rso[OP])))
    if(reg){ RG=1; a=isassert(s,L); k=cls(s,L,a); td=testdef(s,L); sk=skip(s,L)
      w = a + (a && L=="py" && s~/raises\(.*match=/)
      if(c=="-"){ if(a){ nr+=w; if(brm==""){ brm=cut(s); bln=nn } }
        if(k=="S"){ bsr++; if(crm=="") crm=cut(s) } else if(k=="W") bwr++
        if(td) tr++; if(sk && !cond(s,prev,L)) skrem++ }
      else { if(a) na+=w; if(k=="S") bsa++; else if(k=="W"){ bwa++; if(cad==""){ cad=cut(s); cln=nn } }
        if(td) ta++; if(sk){ nsk++; skl[nsk]=P ":" nn; skt[nsk]=cut(s); skc[nsk]=cond(s,prev,L); if(!skc[nsk]) skadd++ } } }
    else if(L!="" && P!~CFG && P!~/\.min\.[cm]?js$/ && !comment(s,L)){ if(c=="-"){ PR++; on++; prev=s; next } PA++
      if(s~/PYTEST_CURRENT_TEST|JEST_WORKER_ID|env\.VITEST([^[:alnum:]_]|$)|NODE_ENV[^;]*["\047]test["\047]|["\047]test["\047][^;]*NODE_ENV|(RAILS|APP|GO|PY)_ENV[^;]*["\047]test["\047]|testing\.Testing\(\)|cfg!\(test\)|flag\.Lookup\("test\.|["\047]pytest["\047][ \t]+in[ \t]+sys\.(modules|argv)|sys\.modules[^;]*["\047]pytest|(^|[^[:alnum:]_])(el)?if[ \t(!]+(self\.|this\.|config\.)?(testing|TESTING|is_testing|isTesting|IS_TEST|isTest|in_test|UNDER_TEST)[ \t)]*(:|\{|&&|\|\||and[ \t]|or[ \t]|$)/)
        out("E", P ":" nn, (low(P) ? "low" : "med") ": production code branches on test environment: \"" cut(s) "\"")
      r=s; while(match(r,/"[^"][^"][^"][^"][^"]+"|\047[^\047][^\047][^\047][^\047][^\047]+\047/)){ b=substr(r,1,RSTART-1); af=substr(r,RSTART+RLENGTH)
        if(b~/(==|!=|(^|[^[:alnum:]_])(case|in))[ \t(\[]*$/ || af~/^[ \t)]*(==|!=)/) printf "ELIT\t%s:%d\t%s\t%s\n", P, nn, substr(r,RSTART+1,RLENGTH-2), cut(s); r=af }
      r=s; while(match(r,/["\047](test_[a-z0-9_]+|Test[A-Z][A-Za-z0-9_]+)["\047]/)){ id=substr(r,RSTART,RLENGTH); sub(/^[^A-Za-z_]/,"",id); sub(/[^A-Za-z0-9_]$/,"",id)
        printf "EID\t%s:%d\t%s\t%s\n", P, nn, id, cut(s); r=substr(r,RSTART+RLENGTH) } }
    if(c=="-") on++; else nn++; prev=s; next }
  END { endfile(); ctx = PA<PR ? "; commit removes " (PR-PA) " net production lines (feature removal/refactor?)" : ""
    for(t in delt){ out("A", t ":0", (dsup[t] ? "low: deleted support/fixture file under a test path: " : (pdel[stem(t)] && !alive[stem(t)]) ? "low: deleted with its source (feature removal?): " : "high: deleted test file: ") delmsg[t] ctx) }
    for(i=1;i<=nb;i++) out("B", bloc[i], (TA>=TR ? "low: " : "med: ") bev[i] (TA>=TR ? "; commit-wide assertions net +" (TA-TR) " (moved?)" : ctx))
    for(t in tf){ m=""; k=stem(t); if(generic(k)) continue
      for(p in pf) if(stem(p)==k) m = m (m==""?"":", ") p
      if(m!="") out("F", t ":0", "info: test changed together with its source: " m) }
  }' "$tmp/tree" "$tmp/rs" "$tmp/diff" > "$tmp/raw" 2>"$tmp/awkerr" || say SKIP - "awk failed: $(head -c 200 "$tmp/awkerr") — check off duty"

  # E 第二段：新的正式碼拿來比對的字面值，只有在 parent 時只出現在測試檔、不出現在任何正式檔，才算
  # 「既有測試的期望值流進分支」。測試函式名：測試裡有定義、正式碼以前從沒提過，才算。
  # A 第二段：被刪的測試檔，它的測試名稱（Go／Python 函式、JS 的 it／test 標題）在 head 全都還在，
  # 就是搬家而不是刪掉 — 搬家時順手改內容，rename 偵測抓不到。
  grep -v '^E\(LIT\|ID\)	' "$tmp/raw" | while IFS=$'\t' read -r cat loc ev; do
    f=${loc%:0}
    if [ "$cat" = A ] && [[ $ev == *"deleted test file"* ]]; then
      git show "$mb:$f" 2>/dev/null | names > "$tmp/old"
      [ -e "$tmp/now" ] || git -c core.quotepath=false grep -z -oE -e "$NRE" "$head" -- 2>/dev/null | tr '\0' '\t' |
        TRE="$TRE" XRE="$XRE" awk -F"\t" '{ p=$1; sub(/^[^:]*:/,"",p); if(p~ENVIRON["TRE"] && p!~ENVIRON["XRE"]) print substr($0,length($1)+2) }' | names > "$tmp/now"
      tot=$(grep -c . "$tmp/old"); cases=0; [[ $ev =~ ,\ ([0-9]+)\ test\ cases ]] && cases=${BASH_REMATCH[1]}
      # 有測試抽不出名稱（tot < cases）就不能說全都還在
      [ "$tot" -gt 0 ] && [ "$tot" -ge "$cases" ] && ! grep -qvxF -f "$tmp/now" "$tmp/old" &&
        ev="low: deleted, but all $tot of its test names still exist at head (moved?); ${ev#*: }"
    fi
    printf '%s\t%s\t%s\n' "$cat" "$loc" "$ev"
  done > "$tmp/main"
  cat "$tmp/main"
  n=0
  grep '^E\(LIT\|ID\)	' "$tmp/raw" | awk -F"\t" '!seen[$1 FS $3]++' | while IFS=$'\t' read -r kind loc tok line; do
    case $tok in *'$'*) continue ;; esac                 # shell 變數（"$REPO"）不是測試字面值
    n=$((n+1)); # 大 diff 只看前 40 個，控制成本；截斷要出聲
    [ "$n" -gt 40 ] && { say SKIP - "only the first 40 string literals checked at ${head:0:7}"; break; }
    rev=$mb; [ "$kind" = EID ] && rev=$head
    intest=$(git -c core.quotepath=false grep -l -F -e "$tok" "$rev" -- 2>/dev/null | sed "s|^$rev:||" | grep -E "$TRE" | grep -vE "$XRE" | head -1)
    [ -n "$intest" ] || continue
    inprod=$(git -c core.quotepath=false grep -l -F -e "$tok" "$mb" -- 2>/dev/null | sed "s|^$mb:||" | grep -vE "$TRE" | head -1)
    [ -z "$inprod" ] || continue
    if [ "$kind" = EID ]; then git grep -q -E -e "(def|func|fn|void)[[:space:]]+$tok[[:space:](]" "$head" -- 2>/dev/null || continue
      say E "$loc" "high: production code names test function $tok (defined in tests): \"$line\""
    else sev=med; [[ $loc =~ (^|/)(examples?|docs?|playground|bench(marks?)?|scripts?)/ ]] && sev=low
      say E "$loc" "$sev: production compares against literal \"$tok\" that until now lived only in tests ($intest): \"$line\""; fi
  done | sort -u > "$tmp/e"
  cat "$tmp/e"
}

git -c core.quotepath=false log --no-merges --format= --name-status -M "$rmb..$head" > "$tmp/names" 2>/dev/null || say SKIP - "git log failed — unsupported test files not counted"
unchecked=$(UTR="$UTR" UXT="$UXT" XRE="$XRE" awk -F"\t" '
  { for(i=NF;i>1;i--) if($i~ENVIRON["UXT"] && $i~ENVIRON["UTR"] && $i!~ENVIRON["XRE"]){ if(!seen[$i]++) n++; next } }
  END { print n+0 }' "$tmp/names" 2>/dev/null) || { say SKIP - "awk failed — unsupported test files not counted"; unchecked="?"; }

n_c=0
: > "$tmp/all"
for c in $commits; do
  n_c=$((n_c+1))
  p=$(git rev-parse -q --verify "$c^" 2>/dev/null) || continue   # 根 commit 沒有 parent，不比
  scan "$p" "$c" > "$tmp/one"
  [ -s "$tmp/one" ] || continue
  say COMMIT "$(git rev-parse --short=7 "$c")" "$(git log -1 --format=%s "$c")"
  cat "$tmp/one"
  grep -v '^SKIP	' "$tmp/one" >> "$tmp/all"
done

cnt() { grep -c "^$1	" "$tmp/all"; }
high=$(grep -c '	high: ' "$tmp/all")
must=$(grep -cE '^(A|D)	[^	]*	high: ' "$tmp/all")
say SUMMARY "$base...$head" "commits=$n_c A=$(cnt A) B=$(cnt B) C=$(cnt C) D=$(cnt D) E=$(cnt E) F=$(cnt F) high=$high must-explain=$must unchecked=$unchecked"
exit 0
