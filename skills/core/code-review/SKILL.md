---
name: code-review
description: 沿三條軸審查自某個定點以來的 diff — Standards（有沒有遵守這個 repo 的規範？）、Spec（有沒有做到票要求的事？）與 Reuse（倉庫裡有沒有現成的？），並先機械檢查測試有沒有被改弱。當使用者要審查一個分支、一個 PR 或進行中的工作時使用，也對應 "code review"、"review this branch"、「審一下」、「有沒有現成的」、「重複造輪子」、「測試是不是被改弱」等說法。
---

# Code Review

Three-axis review of the changes since a fixed point, uncommitted work included, after one mechanical test-integrity pass.

- **Standards** — does the code conform to this repo's conventions, and pass the waste and bug checks below?
- **Spec** — does it faithfully implement the originating ticket or spec?
- **Reuse** — does the repo already have what the diff wrote from scratch?

Run all three as **parallel sub-agents** so none pollutes another's context: issue the calls together, in the foreground, and report their returned results side by side. Sub-agents must not invoke `/code-review` themselves — one level of review, no recursion.

## 1. Pin the fixed point

Whatever the user gave: a SHA, a branch, a tag, `main`, `HEAD~5`. If they gave nothing, ask. Reviewing against a merge-base you assumed is reviewing a different diff than they meant.

The diff, not the file tree, is both of these; hand both commands to every sub-agent:

```bash
git diff --merge-base <point>              # commits, staged and unstaged changes
git ls-files --others --exclude-standard   # new files — read each one whole
```

When the user or the calling skill asks for **committed work only**, the diff is `git diff <point>...HEAD` alone.

## 2. Test integrity

Before dispatching the axes, run the mechanical pass once, yourself — a script, not a fourth axis:

```bash
bash <this skill's base directory>/check-test-integrity.sh <point>
```

It checks each non-merge commit after the fixed point on its own and prints one line per finding — category, `file:line`, severity, evidence — under a `COMMIT` line, then `SUMMARY`. It only reports; the exit code is always 0.

- **Must fix** — `A` or `D` at `high`: a test file deleted or moved out of the test path, or an unconditional skip, only or xfail added. Fixing means restoring the test, or one sentence the reader can check on why it no longer applies.
- **Judgement call** — `B`, `C` and `E` at `high` or `med`, quoted with their evidence. Fewer assertion lines is not a weaker test: parametrising, helpers and moved assertions all lower the count legitimately.
- `low` and `info` lines stay out of the report.
- `unchecked` above 0: report the count — test files in a language the script cannot read.
- Uncommitted work in the diff: report "test integrity: uncommitted changes not checked" — the script reads commits only.
- A `SKIP` line, or no bash to run it: report "test integrity: not checked" and the reason. Findings printed beside a `SKIP` still count.

A clean pass means "nothing found", never "tests intact". It misses a special case written without a test literal, an answer copied from history, a new test that asserts too little, an edit undone before its commit, and a test removed in a commit that adds as many assertions elsewhere.

## 3. Standards axis

The repo's own documented standards win over everything below. Search the repo for every file that documents how code should be written, and read them; `CLAUDE.md`, `AGENTS.md`, `CODING_STANDARDS.md`, `CONTRIBUTING.md` and `docs/` conventions must be on the list when they exist. Then read the surrounding code — more reliable than any of them.

The smells below are always checked and always reported as **judgement calls, never violations**:

- **Mysterious name** — the name does not say what it does
- **Duplicated code** — same logic in three places, about to drift. This axis owns duplication *inside* the diff; the diff repeating what the repo already has belongs to Reuse.
- **Feature envy** — a function more interested in another object's data than its own
- **Data clumps** — the same three parameters travelling everywhere together
- **Primitive obsession** — a domain concept carried as a bare string
- **Repeated switches** — the same branch on the same type, scattered
- **Shotgun surgery** — one change forcing edits across many files
- **Divergent change** — one file edited for unrelated reasons
- **Speculative generality** — abstraction for a case that does not exist
- **Message chains** — `a.b().c().d()`
- **Middle man** — a class that only delegates
- **Refused bequest** — a subclass that ignores most of what it inherits

**Waste**, on the same footing — judgement calls, checked every time:

- **Needless await** — waiting on a result nothing downstream needs yet
- **Serial by accident** — independent operations run one after another
- **Overly broad operation** — fetching, locking, or invalidating more than the change needs
- **Hot-path bloat** — work or allocation inside a loop or per-request path that belongs outside it

A documented repo standard overrides any of these. Consistency beats a rule from a book.

**Must fix** — two bugs, outside the judgement-call rule and outside any repo override:

- **TOCTOU** — a check and the act it guards separated by a window in which the world can change
- **Leak** — memory or a resource (handle, listener, timer, subscription) acquired without a release path, or a reference held past its life

A reviewer who sees a leak and stays quiet is broken.

## 4. Spec axis

Read the originating ticket or spec. Check the diff against it:

- Every *Done when* condition, literally — met, or not
- **Scope creep** — shipped things the spec did not ask for
- **Silent gaps** — spec items with no code
- **Reinterpretation** — built something adjacent to what was asked

## 5. Reuse axis

For each function or block the diff introduces, search the repo for something that already does the job. Search by **purpose, not name** — the existing one is rarely called the same thing. Cover the whole repo, conventional homes first (`utils`, `helpers`, `lib`, `shared`), then the dependencies already in the lockfile — an installed package counts as existing code. Adding a dependency is a decision for the reader, never a finding.

Every finding puts both candidates on the table: the diff's location and the existing one's path, so the reader compares them in one glance. Always a judgement call — the existing one may be worse, or on its way out. Choosing is the reader's job; finding the pair is this axis's.

## 6. Report

When the diff holds uncommitted work, open with the list of uncommitted files reviewed, so the reader can discount the unrelated ones. Then three columns side by side, most severe first, then the §2 lines under their own heading. Each finding: file and line, one sentence on the defect, and the concrete failure — inputs or state, and what breaks.

Separate **must fix** from **judgement call**. A review where everything is urgent gets ignored wholesale.

Say plainly when an axis found nothing, and when §2 found nothing or did not run. Manufactured findings to look thorough cost more than they are worth.
