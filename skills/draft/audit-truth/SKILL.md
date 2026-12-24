---
name: audit-truth
description: 持續性稽核刀：把真相層逐條比對程式碼與兄弟文件 — 說法不同是語意矛盾，說法相同是文件快取資訊；出問卷裁決（矛盾一題一判對錯、快取一份文件一題判刪留），裁決落在 ticket 與 commit，不另開帳本，宿主已有漂移總帳才寫進宿主格式。/bootstrap-truth 的成對守衛。
disable-model-invocation: true
---

# Audit Truth

The standing guard of the truth layer. `/bootstrap-truth` establishes truth once; this knife audits it for as long as the project lives. It is the **only contradiction engine** in the skill set — a skill that needs contradiction detection dispatches a sub-agent to apply these rules, never reimplements them.

This knife audits and files. It never rewrites the documents it audits — fixes are separate changes, filed as tickets in the project's tracker.

## Scope — one comparison, two findings, everything else keeps

Every claim is compared with its counterpart — the code it describes, or a sibling document stating the same fact. Two results are findings: **Divergent** (a semantic contradiction) and **Equal** (文件快取資訊). The rest stays out of the questionnaire.

[`CARDING.md`](CARDING.md) owns the comparison: the comparison table, the four results, what is a finding and what is a note, and the evidence form that the questionnaire and the tickets also use. Read it before step 2.

Missing docs are `/bootstrap-truth`'s territory; taste is nobody's.

## The record — tickets while open, commits once settled

There is no ledger file; the comparison table is scratch and holds no verdict. A verdict lives in two places over its life:

- **Open** — the ticket that carries it. Drift tickets are maintenance work, so the open ones on the 遠端議題 side are the list of adjudicated-but-unfixed contradictions. On a local markdown tracker a ticket cannot outlive its branch, so tickets exist only for verdicts this branch will fix; a verdict that must wait goes to the host ledger below.
- **Settled** — the commit that closed it. Its body carries one **Adjudicated bullet** per verdict, in the `/git-commit` bullet shape:

  ```
  - Adjudicated 程式碼對: docs/03 §3.2 vs commands.ts applyNext — cap applies only to auto-scheduling
  ```

  `git log --grep=Adjudicated` lists every verdict in the current history; `--all` adds the other branches. A body bullet, never a trailer — `/git-commit` forbids trailers and `guard-git` blocks them.

A host that already keeps a drift ledger (a spec-drift-ledger, a doc-debt register — anything recording doc↔code divergence and its adjudications) is the exception: write verdicts **in the host's format, into the host's file**, mapping onto the host's verdict classes; a verdict that fits no host class → ask the user, never invent a class. Never open a ledger where none exists, and never a second one beside a living one. On a local markdown tracker the host ledger is also where a verdict waits when this branch will not fix it; with no host ledger, only the verdicts this branch will fix are adjudicated and filed, and the rest stay in the report for the next run to find again.

## Run

1. **Scope.** The user names the truth documents and code areas to scan; unnamed → the whole truth layer. Locate the host ledger, if any. Read the open tickets from the 遠端議題 side only (the remote section of `docs/agents/issue-tracker.md` says how); with no remote recorded, look only at the host ledger. A finding recorded in the host ledger, or covered by the Done when of any open ticket, with or without the word drift — contradiction or 文件快取資訊 — is skipped and listed in the report as already filed.
   - **Prior verdicts** — `git log --all --grep=Adjudicated` covers every branch. Bullets missing from `HEAD`'s history were settled and then left the line being scanned: tell the user how many there are, on which commit and branch, before any dispatch — in the cost-gate message when there is one. A run dispatched by another skill returns them with its findings. They are evidence for step 3; only an `Adjudicated 留` in `HEAD`'s history takes a finding off the questionnaire.
   - **Cost gate** — for a scope the user left unnamed. Before any dispatch, report the document count, their total size, and the estimated tokens, then wait. The user picks the whole layer, a batch, or documents to scan twice. A batch becomes this run's scope, and the report lists the documents left for a later run. Estimate by sub-agent, since each costs about the same whatever it cards: settle how many the scope needs, at most about 45 KB of documents each, and count about 300k tokens per sub-agent per pass. Call it rough, and say it leaves out the main conversation. A named scope, or a run dispatched by another skill, goes straight to step 2.
2. **Card claims.** Fan out sub-agents over the truth documents. Each dispatch gives the absolute path of `CARDING.md`, the assigned documents, the code and sibling documents to compare against, the findings already filed, and its own scratchpad path for the table. The sub-agent reads `CARDING.md` itself — send the path, not a paraphrase. Sub-agents must never invoke this skill.
   - Each document is scanned once unless the user asked for two passes. The second pass goes to a different sub-agent, whose dispatch carries nothing from the first — no table, no path to one, no finding of that pass; the already-filed list still goes in. A claim both passes carded is one row in the merged table, and that row keeps every counterpart either pass opened; where the two results differ, reopen the sources and decide.
   - Before merging, run `check-table.py` on each returned table, as `CARDING.md` shows; a table that fails goes back to its sub-agent. Then merge them and apply the sort rule in `CARDING.md` across all of them. A contradiction that only the merge reveals goes through the same refutation, and its rows are corrected in the merged table — the report counts from that table. Group each contradiction with every location the scan found stating that fact.
   - Done when every document in scope has a table that meets the `CARDING.md` completion criterion.
3. **Questionnaire the findings**, applying the `/to-questionnaire` rules — read its `SKILL.md` first if the rules are not in context (the Skill tool cannot load user-triggered skills). Write the file to the scratchpad, never into the repo. One question per contradiction: both sources in the evidence form, every location the scan found stating the fact, the divergence, options drawn from the host ledger's verdict classes when adapting, else 文件對／程式碼對／都錯／不確定. When both sources are documents, the options are 以 <source A> 為準／以 <source B> 為準／都錯／不確定, each source named by file, plus heading when they share one. The 程式碼對 questions go last; every other recommendation comes first, where the user's attention is fresh. Each question carries a recommended verdict (`➡️`) with a one-line evidence basis — the `/grilling` split applies: evidence is this skill's to gather, the verdict is the user's. Before recommending, run `git log --all --grep=Adjudicated -- <file>` for every source; a prior verdict on any of them goes into the evidence basis verbatim, marked when it is outside `HEAD`'s history — newer is not truer, and the user decided this once already. No evidence basis → recommend 不確定.
   - 文件快取資訊 gets a **section of its own**, after the contradictions, so it is scanned apart from the right-or-wrong verdicts. One question per document: a numbered list of its copies, each with the copy and its owner in the evidence form, options **刪／留**, recommended 刪. This replaces the one-idea-per-question rule of `/to-questionnaire`. Accepting the question accepts each item's recommendation; the user names exceptions by number. Recommend 留 for an item only when finding the owner is itself expensive — the one case the cache earns its load. A row mixing a derivable value with judgment (a default plus the reason it was chosen) offers to cut only the **derivable fragment**, replaced by a pointer to the owner (file + symbol); the judgment stays. A copy that is already a location in a contradiction is settled by that verdict and stays off the list. A claim with a prior `Adjudicated 留` in `HEAD`'s history stays off it too and is listed in the report — the user decided it once already.
4. Stop; the user adjudicates. On a local markdown tracker the user also says which verdicts this branch will fix now; the rest go to the host ledger, or stay unadjudicated when there is none.
5. **File the tickets**, applying the `/to-tickets` rules — read its `SKILL.md` first if the rules are not in context. Ticket shape, sizing, and cite-truth-by-name apply; a drift ticket has no tracer bullet. When adapting to a host ledger, record the verdicts there first, then file. On a local markdown tracker file tickets only for the verdicts this branch will fix, and fix them all before the PR opens — the CI issues check fails a branch that still holds any.
   - One ticket per verdict, 不確定 included; verdicts changing the same file merge into one. The title or Context carries the word **drift**, which tells it apart from feature work.
   - **Done when** follows from the verdict — 文件對: the code behaves as the document states, with a test covering it; 程式碼對: the document states what the code does; 以 <source> 為準: every location states what that source states; 都錯: both; 不確定: one side changed to match the other, with the basis named in the commit. Whatever the verdict, the Done when names every location from the question, and each one ends up stating the settled fact.
   - **Context** carries every location in the evidence form and the divergence. The ticket is the record while it is open; nothing points elsewhere.
   - **Notes** carries the Adjudicated bullet verbatim, for the closing commit's body.
   - 文件快取資訊 files **one ticket per document**, holding every 刪 verdict on it, and carries the word **drift** like the rest. **Done when**: each listed copy is cut and pointed at its owner in a fact-neutral cut-commit — words removed, no fact changed. Its Notes carry one Adjudicated bullet per verdict on that document, 留 included (`- Adjudicated 留: docs/03 §4.1 retry ceiling — owner lookup spans three services`), so the next run finds the 留 in `git log` and does not ask again. A document with only 留 verdicts and no ticket leaves them in the report; the next run asks again.
   - Publish directly — the human gate is step 4, and the ticket list goes in the step 7 report. `/to-tickets`' show-before-publishing gate is intentionally skipped here: the tickets carry verdicts the user already made.
   - Done when every verdict from step 4 maps to a ticket id. A verdict without a ticket is a finding buried at the scene.
6. **Commit** when the tracker is local files (or a host ledger was written), loading the `/git-commit` skill via the Skill tool — **mandatory**. Stage only the tickets and the host ledger. The body says which tickets were filed; the Adjudicated bullets belong to the closing commits, not this one.
7. **Report**: scope and the commit SHA scanned, the documents scanned twice, mechanical-check status at scan time, contradictions found, 文件快取資訊 found with its 刪／留 split, tickets filed (ids), verdicts deferred to the host ledger, contradictions already filed, items noted-but-kept. Per document, the count of each of the four results; then every `Unchecked` row with its reason. Close with the limit: One pass does not prove the documents are free of contradictions — write it in the user's language.

## Cadence

No scan cadence lives in this skill. The user runs it when drift hurts — before a release, after a big merge, when the docs stop being trusted.

## When dispatched by another skill

`/bootstrap-truth` runs this knife inside a sub-agent during its Phase A: the sub-agent executes steps 1–3 only (scope, card, draft the questionnaire) and returns the material for both findings — the human gate and any writes belong to the host skill. That sub-agent coordinates step 2: it fans out the carding sub-agents, or, where it cannot dispatch, cards the documents itself under `CARDING.md`. A sub-agent running this skill must not invoke it again.

## Rationalization table

| Excuse | Reality |
| --- | --- |
| "They match, so there's nothing to report" | Outside the document that owns the fact, every match is a copy, waiting for the next refactor to become a contradiction. The owner's own row is **Holds** and stays. |
| "This doc is old, it's surely stale" | Staleness without a contradicting counterpart is not a finding. Two sources or it keeps. |
| "The fix is one line, I'll edit the doc now" | An audit that edits its own subject can't be trusted next run. Verdicts to tickets; the fix rides the ticket's commit. |
| "The host ledger's classes don't fit, I'll start a clean one" | Two ledgers means neither is trusted. Map onto the host's classes or ask. |
| "The code is newer, so the code is right" | Newer is not truer. Divergent facts go to the user, with evidence on both sides. |
| "Options are enough — recommending would bias the user" | An adjudicator who read both sources and says nothing is withholding its homework. Recommend with the evidence basis; the verdict stays the user's. |
| "While scanning I found a bug" | A bug found is a ticket, not a detour. The scan finishes its coverage. |
| "I'll note this one in the report / in a doc, a ticket is overkill" | A finding parked in prose is a finding buried — four sat in a ledger's tail for a week, unexecuted. Anything that demands a change is a ticket. |
| "The ticket gets deleted when done, so the verdict is lost" | The closing commit's Adjudicated bullet is the durable record; `git log --grep=Adjudicated` finds it without a file. |
| "`file:line` is precise, that's enough" | A line number points into a file that moves under it. Symbol and quote survive the next refactor; the line does not. |
