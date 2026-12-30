---
name: to-spec
description: 把當前對話收斂成一份規格，並發佈到議題追蹤器。
disable-model-invocation: true
argument-hint: 預設本機、不建驗收議題；remote 放遠端，acceptance 建驗收議題，可並用
---

# To Spec

Collapse what the current conversation settled into a written spec, then publish it.

**No interview.** This skill synthesises what was already decided. The one exception is a must-ask question (see *Ask before publishing*). A spec that papers over an unresolved branch buys nothing.

The issue tracker was configured by `/setup-skills` — read `docs/agents/issue-tracker.md`. If it is missing, tell the user to run `/setup-skills` first; resume after the tracker is configured.

## Shape

```markdown
# <what is being built>

## Why
The problem, in the user's terms. One paragraph.

## Scope
What this covers.

## Promises
Every testable commitment this spec makes, one line each, carrying a frozen
ID: `<ID> — <the behaviour promised>`. Everything downstream — test
cases, test markers, the blueprint's traceability table — keys on these.

## Success indicators
Optional. 2–4 outcomes measured after release, each with a target value and
the milestone at which it is measured. Omit the section when nothing will be
measured after release.

## 交付段
Remote spec only: one line per PR, in delivery order, per the 交付段
section of `docs/agents/issue-tracker.md`. Omit on a local spec.

## Terms
Optional. Each term the conversation settled whose definition is not yet true
in the code, written as a `GLOSSARY.md` entry (term, definition, `_Avoid_`).
`/implement` moves each entry into `GLOSSARY.md` with the change that makes it
true. Omit the section when there is none.

## Out of scope
What it deliberately does not, and why. Load-bearing — this is the section
that stops the build drifting.

## Decisions
Each decision from the conversation, with the alternative that was rejected.
Link to an ADR where one exists rather than restating it.

## Open questions
What is still unresolved, and what would settle it. Empty is fine. Hiding
one here is not.
```

## Promise IDs

A **promise** is a commitment this spec makes that something downstream can test.

**The ID format is the project's, not this skill's.** A project with a requirement numbering scheme already in use (`FR-REF-03`, `NFR-Aud-004`, `SC-16`) keeps it — issuing a parallel scheme beside a working one creates a second source of truth for the same fact, and every downstream reference then has two names to disagree over. Only a project with no scheme gets one issued here: `PR-<AREA>-NN`, area from the project's domain language, reusing the areas `/uat-cases` already issued against when a case list exists. What this skill owns is the discipline, whatever the prefix:

**Issued once, frozen forever, never reissued.** Two kinds of change, two outcomes:

- **Wording only** — the promise keeps its number.
- **Meaning** — it gets a new ID. The test: if any existing test assertion would have to change, the meaning changed. The old line becomes `<ID> — retired：由 <新 ID> 取代`, so anything still citing the old ID points at a retired line, which the truth-map check /setup-skills installs reports.

A promise that is dropped keeps its line, flipped to `retired` with a one-line reason — the retired line standing in the truth layer is what makes "never reissue" checkable by grep instead of by archaeology. Same discipline `/uat-cases` holds for `TC-` numbers, and for the same reason: a renumbered promise silently breaks every test marker, case and traceability row pointing at it.

Read the IDs already issued before issuing more. The ledger is the truth layer — promise text lives in the `## Promises` of `docs/capabilities/`, and the consolidated volumes and the test blueprint's traceability table cite those IDs — not the published spec, which a local markdown tracker deletes when the work lands (`/implement` moves the promises across first). Until a promise has landed, the spec that issued it is its only home, so read the open specs `docs/agents/issue-tracker.md` points at as well.

Specs written before IDs existed get numbered **on demand** — a promise takes a number when something downstream first needs to cite it, never in one sweep. Bulk numbering freezes hundreds of IDs the moment it writes them, and most are never cited.

## Ask before publishing

List every question the conversation left open, then sort each by one test: **would its answer add, change or drop a promise?**

- **The user put it off** ("decide later") → `## Open questions`, unasked, whatever its answer would change.
- **Yes, and the user has taken no position** → **must-ask**. "The build can start without it" is not part of the test.
- **No** → `## Open questions`, unasked.

A promise the user's own words entail is an inference: write it, and list it in the closing report. A promise their words do not entail is a guess, and its question is must-ask.

Then count the must-ask questions:

- **None** → publish.
- **1–3** → stop before writing the file. Number them, give each a recommended answer, word each so "yes" accepts it, and say that a plain yes takes every recommendation. After each reply, sort and count again: a question left unanswered, or a new one the reply raised, is asked before publishing. For a remote spec, ask them together with the draft; a plain yes accepts both, and an answer that changes the draft means showing it again for approval.
- **More than 3** → the interview was not finished. Write nothing, list the questions, and end with the next step: `/grill-with-docs` (more than 3 must-ask questions). *Finish* is for a published spec; skip it.

## Rules

- **Use the project's vocabulary.** Read `GLOSSARY.md` first. A spec that invents its own words forces a translation step on every reader.
- **A promise that cannot be enumerated is not a promise.** 「登入要好用」 cannot be traced or tested; 「會員以正確憑證登入後導向儀表板」 can. A Scope line that resists being written as a numbered promise means the conversation left it vague — that is an open question, not a number.
- **A success indicator is measured, not tested.** Anything a test assertion can check is a promise. An indicator nobody will actually measure is cut; one missing its target value or milestone goes under Open questions.
- **Behaviour, not implementation.** The spec says what must be true. How to build it is `/to-tickets` and `/implement`.
- **Do not invent.** Anything not settled in the conversation goes through *Ask before publishing*. Filling a gap with a plausible guess is how a spec quietly becomes wrong.
- **A local spec publishes first, a remote one shows its draft first.** A local commit can be undone: publish it, and a change the user asks for lands as another commit. An open spec already covering this work is updated in place, its promise IDs kept. A remote issue cannot be recalled: show the full draft, ask with only the points that need the user's judgement, and create the issue once they approve.

## Finish

**Route.** The destination follows the criteria at the top of `docs/agents/issue-tracker.md` — the criteria live there only. The default is 本機議題, published directly. The `remote` argument → 遠端議題. The one proposal: when the work is expected to take more than one PR, propose 遠端議題 with a one-line reason, and the user confirms once. A spec going remote carries the `## 交付段` section. No remote recorded → local, and a `remote` argument is reported as unavailable.

**Acceptance issue — argument only.** With the `acceptance` argument, create one on the remote alongside the spec, carrying a copy of any `## Success indicators`; the PR references it with the non-closing form recorded in that file, so a person closes it after accepting. The argument is the only trigger. A spec with `## Success indicators` and no acceptance issue → the publish report says in one line that the indicators have no acceptance issue to be measured against, and that re-running with `acceptance` or creating one by hand keeps them. No remote recorded → an `acceptance` argument is reported as unavailable.

Publish per `docs/agents/issue-tracker.md` and report the URL or path. On a local markdown tracker, publishing is writing the file **and** committing it; an uncommitted spec is still a draft.

**Commit — mandatory, commit only.** Load the `/git-commit` skill via the Skill tool — mandatory — for the files this skill wrote. Nothing written → no commit.

Then close with these, in the session's language, and nothing else beyond the argument and indicator notices above:

1. Where the spec is.
2. The points that need the user's judgement — whatever this skill decided that the conversation did not. None → leave it out.
3. The next step as **one hop tagged with its trigger** — the first match, since each later skill reports its own:
   - `/to-architecture` — a multi-session build whose stack, data model or API contracts are not yet in the truth layer.
   - `/frontend-spec` — the spec has a UI surface.
   - `/to-tickets` — a multi-session build.
   - `/implement` — one session of work.
4. One line saying that running the next hop is the confirmation, and replying instead changes anything. For a local spec that run is the approval; its commit is not.
