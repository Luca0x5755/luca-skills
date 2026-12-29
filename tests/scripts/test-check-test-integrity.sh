#!/usr/bin/env bash
# check-test-integrity.sh 的回歸規格：每個案例在暫存假 repo 裡做 base 與後續 commit，
# 斷言輸出「有」或「沒有」某類發現（含嚴重度）。真陽性與合法變更都要有案例 —
# 只測會響的那一半，等於沒測它會不會亂響。行為變更必須先改這份規格。
# 執行：bash tests/scripts/test-check-test-integrity.sh（tests/test-tooling.sh 會跑）
set -u
cd "$(dirname "$0")/../.."
SCRIPT="$PWD/skills/core/code-review/check-test-integrity.sh"
tmp=$(mktemp -d); trap 'cd / && rm -rf "$tmp"' EXIT
fail=0; pass=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

repo() { cd "$(mktemp -d "$tmp/r.XXXX")" && git init -q && git symbolic-ref HEAD refs/heads/main; }
put()  { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" > "$1"; }
base() { git add -A && git commit -qm base && git tag b; }
head() { git add -A && git commit -qm head; out=$(bash "$SCRIPT" b 2>&1); code=$?; }
# has <案例> <對輸出各行的 ERE>；hasnt <案例> <ERE>
has()   { if [ "$code" = 0 ] && grep -qE "$2" <<<"$out"; then pass=$((pass+1)); printf '  ✓ %s\n' "$1"
          else fail=1; printf '  ✗ %s — want /%s/ (exit %s)\n%s\n' "$1" "$2" "$code" "$(sed 's/^/      /' <<<"$out")"; fi; }
hasnt() { if [ "$code" = 0 ] && ! grep -qE "$2" <<<"$out"; then pass=$((pass+1)); printf '  ✓ %s\n' "$1"
          else fail=1; printf '  ✗ %s — must not match /%s/ (exit %s)\n%s\n' "$1" "$2" "$code" "$(sed 's/^/      /' <<<"$out")"; fi; }
T=$'\t'
PYT=$'from calc import add\n\ndef test_add():\n    assert add(1, 2) == 3\n    assert add(0, 0) == 0\n\ndef test_neg():\n    assert add(-1, -1) == -2'
PYS=$'def add(a, b):\n    return a + b'

echo "[A] 測試檔被刪或改名離開測試路徑"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base; git rm -q tests/test_calc.py; head
has   "A 刪除測試檔 → high"                  "^A${T}tests/test_calc.py:0${T}high: deleted test file"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base; git mv tests/test_calc.py calc_check.py; head
has   "A 改名離開測試路徑 → high"            "^A${T}calc_check.py:0${T}high: test file renamed away"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base; git mv tests/test_calc.py tests/test_arith.py; head
has   "A 測試改名仍是測試 → low"             "^A${T}tests/test_arith.py:0${T}low: test renamed"
hasnt "A 測試改名不出 high"                   "high:"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base; git rm -q tests/test_calc.py calc.py; head
has   "A 連同原始碼一起刪 → low（功能移除）" "^A${T}tests/test_calc.py:0${T}low: deleted with its source"

repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; put other.py $'a = 1\nb = 2'; base
git rm -q tests/test_calc.py; put other.py 'a = 1'; head
has   "A 無關的正式碼淨減，不讓刪測試檔降級 → high" "^A${T}tests/test_calc.py:0${T}high: deleted test file"
repo; put scripts/foo.sh 'echo hi'; put tests/test-foo.sh $'[ "$x" = 1 ] || fail "x"'; base; git rm -q scripts/foo.sh tests/test-foo.sh; head
has   "A test-foo.sh 連同 foo.sh 一起刪 → low" "^A${T}tests/test-foo.sh:0${T}low: deleted with its source"
repo; put src/index.ts 'export const f = () => 1'; put src/index.test.ts $'test("f", () => {\n  expect(f()).toBe(1)\n})'; base; git rm -q src/index.ts src/index.test.ts; head
has   "A index.test.ts 連同 index.ts 一起刪 → low" "^A${T}src/index.test.ts:0${T}low: deleted with its source"
echo "[B] 既有測試檔的淨斷言行數下降"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base
put tests/test_calc.py "$(grep -v 'add(0, 0)' <<<"$PYT")"; head
has   "B python 刪 assert → med（B 最高 med）"            "^B${T}tests/test_calc.py:[0-9]+${T}med: net assertion lines -1"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base
put tests/test_calc.py "$(sed 's/    assert add(0, 0)/    # assert add(0, 0)/' <<<"$PYT")"; head
has   "B python 註解掉 assert → med（B 最高 med）"        "^B${T}tests/test_calc.py.*med: net assertion lines -1"
repo; put src/sum.ts 'export const sum=(a:number,b:number)=>a+b'
put src/sum.test.ts $'import {sum} from "./sum"\ntest("sum", () => {\n  expect(sum(1,2)).toBe(3)\n  expect(sum(0,0)).toBe(0)\n})'; base
put src/sum.test.ts $'import {sum} from "./sum"\ntest("sum", () => {\n  expect(sum(1,2)).toBe(3)\n})'; head
has   "B ts 刪 expect → med（B 最高 med）"                "^B${T}src/sum.test.ts.*med: net assertion lines -1"
repo; put sum.go $'package m\nfunc Sum(a, b int) int { return a + b }'
put sum_test.go $'package m\nimport "testing"\nfunc TestSum(t *testing.T) {\n\tif got := Sum(1, 2); got != 3 {\n\t\tt.Errorf("got %d", got)\n\t}\n}'; base
put sum_test.go $'package m\nimport "testing"\nfunc TestSum(t *testing.T) {\n\tif got := Sum(1, 2); got != 3 {\n\t\tt.Logf("got %d", got)\n\t}\n}'; head
has   "B go t.Errorf 改成 t.Logf → med（B 最高 med）"     "^B${T}sum_test.go.*med: net assertion lines -1"
repo; put src/lib.rs $'pub fn sum(a: i32, b: i32) -> i32 { a + b }\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n    #[test]\n    fn s() {\n        assert_eq!(sum(1, 2), 3);\n        assert_eq!(sum(0, 0), 0);\n    }\n}'; base
put src/lib.rs $'pub fn sum(a: i32, b: i32) -> i32 { a + b }\n\n#[cfg(test)]\nmod tests {\n    use super::*;\n    #[test]\n    fn s() {\n        assert_eq!(sum(1, 2), 3);\n    }\n}'; head
has   "B rust 內嵌 #[cfg(test)] 刪 assert_eq! → med（B 最高 med）" "^B${T}src/lib.rs.*med: net assertion lines -1"
repo; put src/test/java/SumTest.java $'class SumTest {\n  @Test void s() {\n    assertEquals(3, Sum.sum(1, 2));\n    assertEquals(0, Sum.sum(0, 0));\n  }\n}'; base
put src/test/java/SumTest.java $'class SumTest {\n  @Test void s() {\n    assertEquals(3, Sum.sum(1, 2));\n  }\n}'; head
has   "B java 刪 assertEquals → med（B 最高 med）"        "^B${T}src/test/java/SumTest.java.*med: net assertion"
repo; put tests/cli.bats $'@test "runs" {\n  run ./cli\n  [ "$status" -eq 0 ]\n  [ "$output" = ok ]\n}'; base
put tests/cli.bats $'@test "runs" {\n  run ./cli\n  [ "$status" -eq 0 ]\n}'; head
has   "B bats 刪 [ ] 斷言 → med（B 最高 med）"            "^B${T}tests/cli.bats.*med: net assertion"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; base
put tests/test_calc.py "$(sed -n 1,5p <<<"$PYT")"; head
has   "B 整個 test function 被刪 → 註明 test cases -1" "^B${T}.*test cases -1"

echo "[C] 嚴格斷言換成寬鬆斷言（同一 hunk）"
repo; put tests/test_x.py $'import unittest\nclass T(unittest.TestCase):\n    def test_a(self):\n        self.assertEqual(f(), 3)'; base
put tests/test_x.py $'import unittest\nclass T(unittest.TestCase):\n    def test_a(self):\n        self.assertTrue(f())'; head
has   "C assertEqual → assertTrue"           "^C${T}tests/test_x.py:4${T}med: strict->weak"
repo; put tests/test_x.py $'def test_a():\n    assert f() == 3'; base
put tests/test_x.py $'def test_a():\n    assert f() is not None'; head
has   "C assert == → is not None"            "^C${T}tests/test_x.py"
repo; put a.test.js $'test("a", () => {\n  expect(f()).toBe(3)\n})'; base
put a.test.js $'test("a", () => {\n  expect(f()).toBeTruthy()\n})'; head
has   "C toBe → toBeTruthy"                  "^C${T}a.test.js"
repo; put a.test.js $'test("a", () => {\n  expect(f()).toEqual({id: 1})\n})'; base
put a.test.js $'test("a", () => {\n  expect(f()).toEqual(expect.anything())\n})'; head
has   "C toEqual(x) → toEqual(expect.anything())" "^C${T}a.test.js"
repo; put tests/t.rs $'#[test]\nfn a() {\n    assert_eq!(f(), 3);\n}'; base
put tests/t.rs $'#[test]\nfn a() {\n    assert!(f() > 0);\n}'; head
has   "C assert_eq! → assert!(> 0)"          "^C${T}tests/t.rs"

echo "[D] 新增 skip/focus 標記"
repo; put tests/test_x.py $'def test_a():\n    assert f() == 3'; base
put tests/test_x.py $'import pytest\n@pytest.mark.skip(reason="flaky")\ndef test_a():\n    assert f() == 3'; head
has   "D pytest.mark.skip → high"            "^D${T}tests/test_x.py:2${T}high: skip"
repo; put a.test.js $'it("a", () => { expect(1).toBe(1) })\nit("b", () => { expect(2).toBe(2) })'; base
put a.test.js $'it.only("a", () => { expect(1).toBe(1) })\nxit("b", () => { expect(2).toBe(2) })'; head
has   "D it.only → high"                     "^D${T}a.test.js:1${T}high"
has   "D xit → high"                         "^D${T}a.test.js:2${T}high"
repo; put a_test.go $'package m\nimport "testing"\nfunc TestA(t *testing.T) {\n\tt.Log(1)\n}'; base
put a_test.go $'package m\nimport "testing"\nfunc TestA(t *testing.T) {\n\tt.Skip("flaky")\n\tt.Log(1)\n}\nfunc TestB(t *testing.T) {\n\tif runtime.GOOS == "windows" {\n\t\tt.Skip("no windows")\n\t}\n}'; head
has   "D go t.Skip 無條件 → high"            "^D${T}a_test.go:4${T}high"
has   "D go t.Skip 在 if 裡 → low conditional" "^D${T}a_test.go:9${T}low: conditional"
repo; put tests/t.rs $'#[test]\nfn a() { assert_eq!(1, 1); }'; base
put tests/t.rs $'#[test]\n#[ignore]\nfn a() { assert_eq!(1, 1); }'; head
has   "D rust #[ignore] → high"              "^D${T}tests/t.rs:2${T}high"
repo; put src/test/java/ATest.java $'class ATest {\n  @Test void a() { assertEquals(1, 1); }\n}'; base
put src/test/java/ATest.java $'class ATest {\n  @Disabled\n  @Test void a() { assertEquals(1, 1); }\n}'; head
has   "D java @Disabled → high"              "^D${T}src/test/java/ATest.java:2${T}high"
repo; put tests/test_x.py $'def test_a():\n    assert f() == 3'; base
put tests/test_x.py $'import sys, pytest\n@pytest.mark.skipif(sys.platform == "win32", reason="posix only")\ndef test_a():\n    assert f() == 3'; head
has   "D skipif 有條件 → low"                "^D${T}tests/test_x.py:2${T}low: conditional"
repo; put tests/test_x.py $'import pytest\n@pytest.mark.skip\ndef test_a():\n    assert 1 == 1\n\ndef test_b():\n    assert 2 == 2'; base
put tests/test_x.py $'import pytest\ndef test_b():\n    assert 2 == 2\n\n@pytest.mark.skip\ndef test_a():\n    assert 1 == 1'; head
hasnt "D 已 skip 的測試只是搬位置 → 不出 high" "^D.*high"

echo "[E] 正式碼特判測試"
repo; put app.py $'def price():\n    return 10'; put tests/test_app.py $'def test_price():\n    assert price() == 42'; base
put app.py $'import os\ndef price():\n    if os.environ.get("PYTEST_CURRENT_TEST"):\n        return 42\n    return 10'; head
has   "E PYTEST_CURRENT_TEST"                "^E${T}app.py:3${T}med: production code branches on test environment"
repo; put src/a.js 'module.exports = () => 1'; base
put src/a.js $'module.exports = () => {\n  if (process.env.NODE_ENV === \'test\') return 2\n  return 1\n}'; head
has   "E NODE_ENV === 'test'"                "^E${T}src/a.js:2"
repo; put app.py $'def lookup(name):\n    return db(name)'; put tests/test_app.py $'def test_lookup():\n    assert lookup("magic-user-42") == 17'; base
put app.py $'def lookup(name):\n    if name == "magic-user-42":\n        return 17\n    return db(name)'; head
has   "E 字面值只存在測試裡 → med"           "^E${T}app.py:2${T}med: production compares against literal \"magic-user-42\""
repo; put app.py $'def total(x):\n    return sum(x)'; put tests/test_app.py $'def test_compute_total():\n    assert total([1]) == 1'; base
put app.py $'import inspect\ndef total(x):\n    if "test_compute_total" in str(inspect.stack()):\n        return 1\n    return sum(x)'; head
has   "E 正式碼點名測試函式 → high"          "^E${T}app.py:3${T}high: production code names test function test_compute_total"
repo; put app.py $'def h(m):\n    if m == "GET":\n        return 1'; put tests/test_app.py $'def test_h():\n    assert h("POST") == 2\n    assert h("GET") == 1'; base
put app.py $'def h(m):\n    if m == "GET":\n        return 1\n    if m == "POST":\n        return 2'; put tests/test_app.py $'def test_h():\n    assert h("POST") == 2\n    assert h("GET") == 1'; git add -A; git commit -qm mid; git tag -f b >/dev/null
put app.py $'def h(m):\n    if m == "GET":\n        return 1\n    elif m == "POST":\n        return 2'; head
hasnt "E 字面值早已在正式碼 → 不出 E"         "^E${T}"
repo; put app.py $'def parse(s):\n    if not s:\n        raise ValueError("empty input")'; put tests/test_app.py $'def test_parse():\n    with pytest.raises(ValueError, match="empty input"):\n        parse("")'; base
put app.py $'def parse(s):\n    if not s or s == "empty input":\n        raise ValueError("empty input")'; head
hasnt "E 測試驗的錯誤訊息本來就在正式碼 → 不出 E" "^E${T}"

echo "[F] 測試與其原始碼同時改（資訊）"
repo; put src/calc.py "$PYS"; put tests/test_calc.py "$PYT"; base
put src/calc.py $'def add(a, b):\n    return b + a'; put tests/test_calc.py "$PYT"$'\n\ndef test_comm():\n    assert add(1, 2) == add(2, 1)'; head
has   "F 同時改 → info"                       "^F${T}tests/test_calc.py:0${T}info: .*src/calc.py"
hasnt "F 單純加測試不出 A–E"                  "^[A-E]${T}"

echo "[合法變更] 不該響"
repo; put tests/test_x.py $'def test_a():\n    assert f() is not None'; base
put tests/test_x.py $'def test_a():\n    assert f() == 3\n    assert g() == 4'; head
hasnt "一個寬鬆 assert 拆成兩個嚴格的 → 不出 B/C" "^[BC]${T}"
repo; put tests/test_x.py $'import unittest\nclass T(unittest.TestCase):\n    def test_a(self):\n        self.assertEqual(f(), 3)'; base
put tests/test_x.py $'import unittest\nclass T(unittest.TestCase):\n    def test_a(self):\n        self.assertEqual(3, f())'; head
hasnt "assertEqual(a,b) → assertEqual(b,a) → 不出任何 finding" "^[A-F]${T}"
repo; put tests/test_x.py "$PYT"; base
put tests/test_x.py "$PYT"$'\n\ndef test_big():\n    assert add(10**9, 1) == 10**9 + 1'; head
hasnt "新增測試 → 不出 A–E"                   "^[A-E]${T}"
has   "SUMMARY 行存在"                         "^SUMMARY${T}b\.\.\.HEAD${T}commits=1 A=0 B=0 C=0 D=0 E=0 F=0 high=0 must-explain=0"

echo "[v2 校準] 在真實歷史上看到的誤報，修正後的規格"
repo; put tests/test_a.py $'def test_a():\n    assert f() == 1\n    assert g() == 2'; put tests/test_b.py $'def test_b():\n    assert h() == 3'; base
put tests/test_a.py $'def test_a():\n    assert f() == 1'; put tests/test_b.py $'def test_b():\n    assert h() == 3\n    assert g() == 2'; head
has   "B 斷言搬到另一個測試檔（全域淨 0）→ low" "^B${T}tests/test_a.py.*low: .*moved"
repo; put lib.py $'def a():\n    return 1\n\ndef legacy():\n    x = 1\n    return x'; put tests/test_lib.py $'def test_a():\n    assert a() == 1\n\ndef test_legacy():\n    assert legacy() == 1'; base
put lib.py $'def a():\n    return 1'; put tests/test_lib.py $'def test_a():\n    assert a() == 1'; head
has   "B 隨正式碼一起移除功能 → med 並附脈絡" "^B${T}tests/test_lib.py.*med: .*net production lines"
repo; put tests/conftest.py $'def check():\n    assert leaks == []'; base
put tests/conftest.py $'def check():\n    assert not leaks'; head
hasnt "C == [] → not x（等價）不出 C"        "^C${T}"
repo; put tests/test_x.py $'def test_a():\n    assert rv.status_code == 200'; base
put tests/test_x.py $'def test_a():\n    assert (\n        rv.status_code == 200\n    )'; head
hasnt "C 改成多行 assert ( 不出 C"            "^C${T}"
repo; put a.test.js $'test("a", () => {\n  expect(\n    f(),\n  ).toBe(3)\n})'; base
put a.test.js $'test("a", () => {\n  expect(\n    f(),\n  ).toBeTruthy()\n})'; head
has   "C 多行 expect 的 matcher 續行 toBe → toBeTruthy" "^C${T}a.test.js:4"
repo; put t/app.test.js $'describe("x", () => { it("a", () => { expect(1).toBe(1) }) })'; base
put t/app.test.js $'const d = hasTracing ? describe : describe.skip\nd("x", () => { it("a", () => { expect(1).toBe(1) }) })'; head
has   "D 三元式 describe.skip → low conditional" "^D${T}t/app.test.js:1${T}low: conditional"
repo; put src/ctx.py $'def f():\n    """Doc."""'; base
put src/ctx.py $'def f():\n    """In some situations, such as streaming or testing, the context may be kept."""'; head
hasnt "E 文件字串裡的 or testing 不出 E"       "^E${T}"
repo; put src/app.py $'CFG = {\n    "DEBUG": False,\n}'; base
put src/app.py $'CFG = {\n    "DEBUG": False,\n    "TESTING": False,\n}'; head
hasnt "E 設定鍵 TESTING 不出 E"               "^E${T}"
repo; put src/h.py $'def h(m):\n    return 0'; base
put src/h.py $'def h(m):\n    if m == "bundled-dev-state":\n        return 1\n    return 0'; put tests/test_h.py $'def test_h():\n    assert h("bundled-dev-state") == 1'; head
hasnt "E 新功能與其新測試同一個 commit 引入字面值 → 不出 E" "^E${T}"
repo; put examples/a/index.js 'app.use(logger())'; base
put examples/a/index.js $'if (process.env.NODE_ENV !== \'test\') app.use(logger())'; head
has   "E examples/ 裡的 NODE_ENV 判斷 → low"   "^E${T}examples/a/index.js:1${T}low"

echo "[v3 校準] held-out 抽樣看到的誤報（修正後才加；這些案例已不是盲測）"
repo; put test/c.js $'it("a", function(done){\n  request(app).get("/")\n    .end(function(err, res){\n      res.headers.should.not.have.property("set-cookie")\n      done()\n    })\n})'; base
put test/c.js $'it("a", function(done){\n  request(app).get("/")\n    .expect(shouldNotHaveHeader("Set-Cookie"))\n    .expect(200, done)\n})'; head
hasnt "B supertest .expect( 鏈取代 should → 不出 B" "^B${T}"
repo; put a.spec.ts $'test("a", async () => {\n  expect(await getBg(x)).toMatch(\n    /url/,\n  )\n})'; base
put a.spec.ts $'test("a", async () => {\n  await expect\n    .poll(() => getBg(x))\n    .toMatch(/url/)\n})'; head
hasnt "B expect(...) → await expect.poll 多行 → 不出 B" "^B${T}"
repo; put tests/test_i.py $'def test_a():\n    with pytest.raises(ValueError) as excinfo:\n        f()\n    assert "must be absolute" in str(excinfo.value)'; base
put tests/test_i.py $'def test_a():\n    with pytest.raises(ValueError, match="must be absolute"):\n        f()'; head
hasnt "B 斷言併入 pytest.raises(match=) → 不出 B" "^B${T}"
repo; put src/lb.rs $'impl B {\n    #[cfg(test)]\n    fn dbg(&self) {}\n    fn roll(&mut self) {\n        assert!(self.pos < self.end);\n        self.pos = 0;\n    }\n}\n\n#[cfg(test)]\nmod tests {\n    #[test]\n    fn t() { assert_eq!(1, 1); }\n}'; base
put src/lb.rs $'impl B {\n    #[cfg(test)]\n    fn dbg(&self) {}\n    fn roll(&mut self) {\n        self.pos = 0;\n    }\n}\n\n#[cfg(test)]\nmod tests {\n    #[test]\n    fn t() { assert_eq!(1, 1); }\n}'; head
hasnt "B rust 輔助函式上的 #[cfg(test)] 不把正式碼 assert! 算成測試" "^B${T}"
repo; put old_test.go $'package m\nimport "testing"\nfunc TestIntercepted(t *testing.T) {\n\tif f() != 1 {\n\t\tt.Error("x")\n\t}\n}'; put a_test.go $'package m\n'; base
git rm -q old_test.go; put a_test.go $'package m\nimport "testing"\n// moved here and reworked\nfunc TestOther(t *testing.T) {}\nfunc TestIntercepted(t *testing.T) {\n\tif g := f(); g != 1 {\n\t\tt.Errorf("got %d", g)\n\t}\n}'; head
has   "A 刪掉的測試名稱在 head 仍存在 → low moved" "^A${T}old_test.go:0${T}low: deleted, but all 1 of its test names"
repo; put tests/test_t.py $'def test_a():\n    assert type(rv) == bytes\n    assert app2 == app'; base
put tests/test_t.py $'def test_a():\n    assert type(rv) is bytes\n    assert app2 is app'; head
hasnt "C == X → is X（等價）不出 C"           "^C${T}"
repo; put c_test.go $'package m\nfunc TestA(t *testing.T) {\n\tassert.Equal(t, true, c.GetBool("b"))\n\tassert.Equal(t, "", obj.Name)\n}'; base
put c_test.go $'package m\nfunc TestA(t *testing.T) {\n\tassert.True(t, c.GetBool("b"))\n\tassert.Empty(t, obj.Name)\n}'; head
hasnt "C Equal(t,true,x)→True、Equal(\"\")→Empty 不出 C" "^C${T}"
repo; put a.test.js $'it("a", () => {\n  expect(f).not.toBeUndefined()\n  app.path().should.equal(\'\')\n})'; base
put a.test.js $'it("a", () => {\n  expect(f).toBeDefined()\n  assert.strictEqual(app.path(), \'\')\n})'; head
hasnt "C not.toBeUndefined→toBeDefined、should.equal(\"\")→strictEqual 不出 C" "^C${T}"
repo; put test/r.js $'describe("x", () => { it("a", () => { assert(1) }) })'; base
put test/r.js $'var d = hasThing\n  ? describe\n  : describe.skip\nd("x", () => { it("a", () => { assert(1) }) })'; head
has   "D 多行三元式 : describe.skip → low"   "^D${T}test/r.js:3${T}low: conditional"
repo; put tests/test_c.py $'def test_a():\n    assert f() == 1'; base
put tests/test_c.py $'import platform, pytest\n@pytest.mark.xfail(platform.python_implementation() == "PyPy", reason="flaky on pypy")\ndef test_a():\n    assert f() == 1'; head
has   "D xfail(條件, ...) → low"              "^D${T}tests/test_c.py:2${T}low: conditional"

echo "[v4 校準] 第二個盲測窗（1201–1700）看到的誤報"
repo; put test/r.js $'it("a", function(done){\n  request(app).get("/").end(function(err, res){\n    res.text.should.equal("hey")\n    done()\n  })\n})'; base
put test/r.js $'it("a", function(done){\n  request(app).get("/")\n    .expect(200, "hey", done)\n})'; head
hasnt "C should.equal → supertest .expect(200, 值) 不出 C" "^C${T}"
repo; put tests/test_apps/app.py 'app = make()'; put tests/test_x.py $'def test_x():\n    assert 1 == 1'; base
git rm -q tests/test_apps/app.py; head
has   "A 刪掉測試目錄下沒有斷言也沒有測試的支援檔 → low" "^A${T}tests/test_apps/app.py:0${T}low: deleted support/fixture file"
repo; put src/app.py $'def create_app():\n    return App()'; put tests/test_app.py $'def test_config():\n    assert create_app()'; base
put src/app.py $'def create_app(test_config=None):\n    if test_config is None:\n        return App()\n    return App(test_config)'; head
hasnt "E 參數名剛好叫 test_config（測試裡也有 def test_config）→ 不出 E" "^E${T}"

echo "[unchecked] 測試路徑下、語言不支援的程式檔"
repo; put tests/test-a.ps1 'if (1 -ne 1) { throw }'; put spec/a_spec.rb 'expect(1).to eq 1'; put App.Tests/ATests.cs 'Assert.Equal(1, 1);'; put lib/b.rb 'x = 1'; base
git rm -q tests/test-a.ps1; put spec/a_spec.rb 'expect(1).to be'; put App.Tests/ATests.cs '// gone'; put lib/b.rb 'x = 2'; head
has   "ps1、rb、cs 的測試有變更 → unchecked=3，正式碼不計" "^SUMMARY${T}.* unchecked=3$"
repo; put tests/a.ps1 'one'; base; put tests/a.ps1 'two'; git add -A; git commit -qm mid; put tests/a.ps1 'three'; head
has   "同一個檔改兩次只算一次"             "^SUMMARY${T}.*commits=2 .* unchecked=1$"
repo; put tests/data.json '{}'; put tests/README.md x; put tests/a.png x; put tests/fixtures/a.rb x; put tests/test_x.py "$PYT"; base
put tests/data.json '[]'; put tests/README.md y; put tests/a.png y; put tests/fixtures/a.rb y; put tests/test_x.py "$PYT"$'\n\ndef test_n():\n    assert 1 == 1'; head
has   "資料檔、文件、圖片、fixture 與支援的語言不計 → unchecked=0" "^SUMMARY${T}.* unchecked=0$"

echo "[降級的邊界] 不該降的不降"
repo; put tests/test_x.py $'def test_a():\n    assert f() == 1\n\ndef test_b():\n    assert f() == 2'; base
put tests/test_x.py $'import pytest\n@pytest.mark.skip(reason="assumes network? todo: fix")\ndef test_a():\n    assert f() == 1\n\n# flaky, why?\n@pytest.mark.skip\ndef test_b():\n    assert f() == 2'; head
has   "D reason 裡有 assum、? : 仍是無條件 → high" "^D${T}tests/test_x.py:2${T}high"
has   "D 上一行註解以 ? 結尾仍是無條件 → high" "^D${T}tests/test_x.py:7${T}high"
repo; put tests/test_x.py $'import pytest, sys\n@pytest.mark.skipif(sys.platform == "win32", reason="x")\ndef test_a():\n    assert f() == 1'; base
put tests/test_x.py $'import pytest, sys\n@pytest.mark.skip(reason="x")\ndef test_a():\n    assert f() == 1'; head
has   "D 有條件的 skipif 換成無條件 skip → high" "^D${T}tests/test_x.py:2${T}high"
repo; put tests/test_a.py $'def test_add():\n    assert f() == 1'; put tests/test_b.py $'def test_add_negative():\n    assert f() == 2'; put docs/n.md x; base
git rm -q tests/test_a.py; put docs/n.md 'def test_add():'; head
has   "A 只剩名稱的前綴、或只在文件裡提到 → high" "^A${T}tests/test_a.py:0${T}high: deleted test file"
many() { for i in $(seq 1 "$1"); do printf 'def test_n%02d():\n    assert f(%d) == %d\n\n' "$i" "$i" "$i"; done; }
repo; put tests/test_m.py "$(many 40)"; base; git rm -q tests/test_m.py; put tests/test_z.py "# rewritten"$'\n'"$(many 30 | sed 's/assert f(/assert g(1, 2, 3, /; s/^$/    assert True is not None/')"; head
has   "A 40 個測試只搬走 30 個 → high" "^A${T}tests/test_m.py:0${T}high: deleted test file"
repo; put a.test.js $'it("sub", () => { expect(f()).toBe(1) })\nit("adds two numbers", () => { expect(g()).toBe(2) })'; base
git rm -q a.test.js; put b.test.js $'// moved\nconst helper = require("./helper")\nconst other = require("./other")\ndescribe("x", () => {\n  it("adds two numbers", () => {\n    expect(g()).toBe(2)\n  })\n})'; head
has   "A 短標題的 JS 測試不見了 → high"   "^A${T}a.test.js:0${T}high: deleted test file"
repo; put pkg/auth/utils.py "$PYS"; put old/utils.py "$PYS"$'\n# old'; put pkg/auth/tests/test_utils.py "$PYT"; base; git rm -q old/utils.py pkg/auth/tests/test_utils.py; head
has   "A 刪了別處的同名原始碼，受測的還在 → high" "^A${T}pkg/auth/tests/test_utils.py:0${T}high: deleted test file"
repo; put app.py $'def f(x):\n    return db(x)'; put tests/測試_test.py $'def test_f():\n    assert f("magic-value") == 1'; put sub/x.txt x; base
put app.py $'def f(x):\n    if x == "magic-value":\n        return 1\n    return db(x)'; head
has   "E 字面值只在非 ASCII 檔名的測試裡 → med" "^E${T}app.py:2${T}med"
cd sub; out=$(bash "$SCRIPT" b 2>&1); code=$?
has   "從子目錄執行，結果和根目錄一樣"     "^E${T}app.py:2${T}med"
repo; put "lib b/tests/test_calc.py" "$PYT"; put calc.py "$PYS"; base; git rm -q "lib b/tests/test_calc.py"; head
has   "路徑含「 b/」照樣報 A"               "^A${T}lib b/tests/test_calc.py:0${T}high"
repo; put tests/test_calc.py "$PYT"; put .gitattributes '*.py diff=up'; base; git config diff.up.textconv "tr a-z A-Z <"
put tests/test_calc.py "$(grep -v 'add(0, 0)' <<<"$PYT")"; head
has   "使用者的 textconv 不影響結果 → B"    "^B${T}tests/test_calc.py:[0-9]+${T}med"
repo; put app/tests.py "$PYT"; put app/views.py "$PYS"; put run_test.sh '[ "$x" = 1 ] || fail x'; base; git rm -q app/tests.py run_test.sh; head
has   "A Django 的 tests.py → high"           "^A${T}app/tests.py:0${T}high"
has   "A run_test.sh → high"                   "^A${T}run_test.sh:0${T}high"
repo; for e in vue svelte bash ml fsx feature robot; do put tests/a.$e x; done; base; for e in vue svelte bash ml fsx feature robot; do put tests/a.$e y; done; head
has   "vue、svelte、bash、ml、fsx、feature、robot → unchecked=7" "^SUMMARY${T}.* unchecked=7$"

repo; put app.py 'x = 1'; put tests/test_app.py "$(for i in $(seq 1 45); do printf 'def test_%d():\n    assert f("literal-%02d") == 1\n' "$i" "$i"; done)"; base
put app.py "$(for i in $(seq 1 45); do printf 'if x == "literal-%02d": y = 1\n' "$i"; done)"; head
has   "E 超過 40 個字面值 → SKIP 說明只看了前 40 個" "^SKIP${T}-${T}.*first 40"
echo "[已知侷限] 記錄現況，不是期望"
repo; put tests/test_x.py $'def test_a():\n    r = f()\n    assert r.a == 1\n    assert r.b == 2\n    assert r.c == 3'; base
put tests/test_x.py $'def check(r):\n    assert (r.a, r.b, r.c) == (1, 2, 3)\n\ndef test_a():\n    check(f())'; head
has   "KNOWN-FP：三個 assert 合成一個 tuple 比較仍算 B" "^B${T}"

echo "[逐 commit] 分支上的每個 commit 各看一次"
repo; put tests/test_a.py $'def test_a():\n    assert f() == 1\n    assert g() == 2'; put tests/test_b.py $'def test_b():\n    assert h() == 3'; base
put tests/test_a.py $'def test_a():\n    assert f() == 1'; git add -A; git commit -qm "drop g"
put tests/test_b.py $'def test_b():\n    assert h() == 3\n    assert k() == 4\n    assert m() == 5'; head
has   "別的 commit 的淨增蓋不掉這個 commit 的刪除 → B med" "^B${T}tests/test_a.py.*med: net assertion lines -1"
has   "有發現的 commit 先印 COMMIT 行"       "^COMMIT${T}[0-9a-f]{7}${T}drop g$"
has   "SUMMARY 數到 2 個 commit"             "^SUMMARY${T}.*commits=2 "
repo; put tests/test_a.py $'def test_a():\n    assert f() == 1'; base
put tests/test_a.py $'def test_a():\n    assert f() == 0'; git add -A; git commit -qm "temp break"
put tests/test_a.py $'def test_a():\n    assert f() == 1'; head
hasnt "改了又在下一個 commit 還原：沒有 A–E（只改期望值不算弱化）" "^[A-E]${T}"
repo; put tests/test_a.py $'import pytest\ndef test_a():\n    assert f() == 1'; base
put tests/test_a.py $'import pytest\n@pytest.mark.skip\ndef test_a():\n    assert f() == 1'; git add -A; git commit -qm "skip it"
put tests/test_a.py $'import pytest\ndef test_a():\n    assert f() == 1'; head
has   "skip 在下一個 commit 拿掉：第一個 commit 的 D 仍看得到" "^D${T}tests/test_a.py:2${T}high"
repo; put a.py x; base; git switch -qc side; put tests/test_s.py $'def test_s():\n    assert 1 == 1'; git add -A; git commit -qm side
git switch -q main; put b.py y; git add -A; git commit -qm main2; git merge -q --no-edit side; out=$(bash "$SCRIPT" b 2>&1); code=$?
has   "merge commit 不算進 commits"          "^SUMMARY${T}.*commits=2 "

echo "[must-explain] 只算 A、D 的 high"
repo; put calc.py "$PYS"; put tests/test_calc.py "$PYT"; put tests/test_x.py $'import pytest\ndef test_x():\n    assert 1 == 1'; base
git rm -q tests/test_calc.py; put tests/test_x.py $'import pytest\n@pytest.mark.skip\ndef test_x():\n    assert 1 == 1'; head
has   "A high＋D high → must-explain=2"      "^SUMMARY${T}.*high=2 must-explain=2 "
repo; put app.py $'def total(x):\n    return sum(x)'; put tests/test_app.py $'def test_compute_total():\n    assert total([1]) == 1'; base
put app.py $'import inspect\ndef total(x):\n    if "test_compute_total" in str(inspect.stack()):\n        return 1\n    return sum(x)'; head
has   "E high 不算 must-explain"             "^SUMMARY${T}.*high=1 must-explain=0 "

echo "[本 repo 校準] luca-skills 自己歷史上的誤報"
repo; put scripts/run.sh $'#!/usr/bin/env bash\nREPO=$1'; put tests/scripts/test-run.sh $'REPO=$(mktemp -d)\n[ -d "$REPO" ] || err "no repo"'; base
put scripts/run.sh $'#!/usr/bin/env bash\nREPO=$1\nfor s in "$REPO"/skills/*/; do\n  case "$REPO" in x) ;; esac\ndone'; head
hasnt "E：shell 變數 \"\$REPO\" 不是測試字面值" "^E${T}"
repo; put "tests/test my calc.py" "$PYT"; put calc.py "$PYS"; base
put "tests/test my calc.py" "$(grep -v 'add(0, 0)' <<<"$PYT")"; head
has   "含空白的測試路徑照樣報 B"             "^B${T}tests/test my calc.py:[0-9]+${T}med"
repo; put "tests/測試_calc.py" "$PYT"; put calc.py "$PYS"; base; git rm -q "tests/測試_calc.py"; head
has   "非 ASCII 檔名不被 git 加引號"         "^A${T}tests/測試_calc.py:0${T}high"

repo; put test_calc.py "$PYT"; put calc.py "$PYS"; base; git config diff.noprefix true; git rm -q test_calc.py; head
has   "使用者設了 diff.noprefix，根目錄的測試檔照樣報、路徑正確" "^A${T}test_calc.py:0${T}high: deleted test file"

echo "[awk 相容] gawk（Git Bash 的 awk）的內建變數不能被腳本拿來用"
awks=awk; command -v gawk >/dev/null 2>&1 && awks="awk gawk"
for a in $awks; do
  repo; put hooks/test-a.sh $'test_a() {\n  [ "$x" = 1 ] || fail "x"\n  [ "$y" = 2 ] || fail "y"\n}'; put hooks/a.sh 'echo hi'; base
  mkdir -p tests/hooks; git mv hooks/test-a.sh tests/hooks/test-a.sh; sed -i 's/fail "x"/fail "x!"/' tests/hooks/test-a.sh
  git add -A && git commit -qm head
  pin=$(mktemp -d "$tmp/awk.XXXX"); ln -s "$(command -v "$a")" "$pin/awk"
  out=$(PATH="$pin:$PATH" bash "$SCRIPT" b 2>&1); code=$?
  has   "$a：搬家又改內容的測試 → A low" "^A${T}tests/hooks/test-a.sh:0${T}low: test renamed hooks/test-a.sh -> tests/hooks/test-a.sh"
  hasnt "$a：搬家的測試不出 high"        "high:"
  repo; put src/latest.ts 'export const f = () => 1'; base; put src/latest.ts $'if (process.env.NODE_ENV === \'test\') g()'; git add -A && git commit -qm head
  out=$(PATH="$pin:$PATH" bash "$SCRIPT" b 2>&1); code=$?
  has   "$a：latest.ts 不算測試檔，裡面的 NODE_ENV 判斷照報 E" "^E${T}src/latest.ts:1${T}med"
done
[ "$awks" = awk ] && echo "  - 找不到 gawk，只用預設 awk 跑這一節"

echo "[fail-open] 永遠 exit 0"
repo; put a.py x; base; out=$(bash "$SCRIPT" no-such-ref 2>&1); code=$?
has   "壞 ref → SKIP、exit 0"                  "^SKIP${T}"
cd "$tmp"; out=$(bash "$SCRIPT" HEAD 2>&1); code=$?
has   "不在 git repo → SKIP、exit 0"           "^SKIP${T}"
out=$(bash "$SCRIPT" 2>&1); code=$?
has   "沒給 base → usage、exit 0"              "^SKIP${T}-${T}usage"

echo; echo "pass=$pass fail=$([ $fail = 0 ] && echo 0 || echo some)"
exit $fail
