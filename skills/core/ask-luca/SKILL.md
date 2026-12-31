---
name: ask-luca
description: 問這個情況該用哪個技能、走哪條流程。這個 repo 的技能路由器。
disable-model-invocation: true
---

# Ask Luca

You don't remember every skill, so ask.

Before stating what a skill does or recommending a step be skipped, read that skill's `SKILL.md` — the summaries here are for orientation only.

A **flow** is a path through the skills. Most work runs along one **main flow**; three **on-ramps** merge onto it. Everything else is standalone or a vocabulary layer running underneath.

## Answering

The answer is directions; the user does the driving. A request to do the work itself ("fix this bug") gets directions too, and the repo stays untouched.

1. **Place the situation** from the message and the conversation. Ask one multiple-choice question only when its answer would change which skill you recommend.
2. **Name the next step** and why it fits, then what follows it in one line. Lay out the whole map only when asked for it.
3. **End with one command to paste**, its arguments filled from what the user said. A fact you lack stays a visibly marked blank.

No skill fits → say so, and suggest handing the agent the work directly.

## Precondition

**`/setup-skills`** — run once per repo before any engineering flow. It records where issues live and where domain docs go. Skills that publish to a tracker are wrong without it.

## Main flow: idea → ship

1. **`/grill-with-docs`** — sharpen the idea by interview, leaving a paper trail in `GLOSSARY.md` and ADRs. No codebase to write into? Run `/grilling` on its own.
2. **Branch — does a question need a runnable answer?** State model, business logic, a UI you have to see. Detour: **`/handoff`** out → fresh session → **`/prototype`** → **`/handoff`** back.
3. **Branch — does a document need writing before the build?** Either of: more than one session of build; a UI surface changes.
   - **Yes** → **`/to-spec`**. Before cutting tickets, write the truth the tickets will build against: **`/to-architecture`** when the change touches tech stack, data model, or API contracts; **`/frontend-spec`** when a UI surface changes. Then **`/to-tickets`**. Each ticket declares its blocking edges. Run **`/implement`** once per ticket, **`/clear`ing context between each one** — each ticket is self-contained, so the last one's context is disposable. A one-session build that only needed its documents skips `/to-tickets` and goes straight to `/implement`.
   - **No** → **`/implement`** right here.

For a whole approved spec with a task graph, **`/implement-spec`** coordinates isolated workers and verified integration; the operator can steer and confirm missing seams, and PR creation follows the tracker. For unattended committed local tickets, **`/run-queue`** keeps bounded retries, parking and PR disclosure; serial by default, optional parallel building with up to three workers with serial integration. Neither flow invokes the other.

`/implement` drives `/tdd` internally and commits, then closes with `/code-review` on that commit. Reach for `/tdd` alone to build one concrete behaviour test-first; `/code-review` alone to review any branch against a fixed point.

### Context hygiene

Steps 1–3 stay in **one unbroken context window** — no compact, no clear, until `/to-tickets` is done. The limit is the **smart zone**: the window (~150k tokens) where the model still reasons sharply. If a session approaches it early, don't push on degraded — `/compact` at the nearest phase boundary and carry on.

At every **phase boundary** — the gap between two chunks of work — there are five options: Continue, `/clear`, `/handoff`, subagent, `/compact`. Read [PHASE-BOUNDARIES.md](PHASE-BOUNDARIES.md) for the ordered tree: the five questions, why **Continue** is ruled out first (primary-source cost), and why `/compact` is the default at the bottom, not the first reach. Make the decision **at** a boundary; mid-phase, continue or split the rest into subagents.

## On-ramps

- **Incoming bugs and requests piling up** → **`/triage`**. Only for issues you did *not* create. Tickets from `/to-tickets` are already agent-ready — do not triage them. Output merges at `/implement`.
- **Something is broken** → **`/diagnosing-bugs`**. For the ones that resist a first glance: intermittent flakes, regressions between two known-good states. Once the fix is in, suggest `/retro` to ask what would have prevented the bug. A missing seam is a reason for the user to run `/improve-codebase-architecture`, not an automatic hand-off.
- **A fog too big for one session** → **`/wayfinder`**. Charts a map of decision tickets and resolves them one at a time, producing **decisions, not deliverables**. When the fog clears it merges at **`/to-spec`** — never straight into `/implement`, which throws the map's linked detail away.
- **A question needs outside evidence** → **`/research`**. Answers it or compiles a list, graded by an outside judge, **evidence, not recommendations**. When the purpose is a decision it merges at **`/grill-with-docs`**.

## Codebase health

- **`/improve-codebase-architecture`** — survey for deepening opportunities. Picking one *generates an idea*, which re-enters the main flow at `/grill-with-docs`.

- **`/retro`** — after a coding session, inspect its primary sources and propose improvements to the agent environment. Mechanical violations get checks; judgement calls stay in review standards. The user selects what to implement.

## Acceptance

Between `/implement` and the merge, for the work someone other than you has to sign off:

- **`/test-blueprint`** — once per project, before the first ticket: propose the test layer layout, the seam list `/tdd` builds against, and the CI schedule. Approval writes `docs/test-blueprint.md`.
- **`/uat-cases`** — derive the acceptance case list from the spec and user stories; TC numbers freeze on issue. Upstream of `/browser-evidence`.
- **`/browser-evidence`** — run a case list into deliverable evidence: screenshots or raw responses, network logs, the version under test. Verdicts are not its job; the evidence PR merges back to the base branch.

## Git flow

The branch lifecycle, one skill per stage — each acts only on what you decided, never guesses:

- **`/git-commit`** — fires on its own when a unit of work is finished and green: stages what the conversation wrote plus what you staged, commits locally, never pushes.
- **`/branch-cleanup`** — for a branch whose spec was cut into several tickets; a single finished ticket goes straight to the PR. Before the PR, read the branch's net diff as one change and card the debris repeated revisions left (documents breaking their owners' rules, swollen user stories, dead code, conflicting final facts); you pick what goes, and it commits each selected group.
- **`/git-merge`** — merge a target branch (usually `main`) into the current one and resolve the conflicts itself; a trade-off conflict aborts the merge and comes back to you as analysis. Commits locally; `/git-pr` pushes.
- **`/git-pr`** — open the PR (English title, Traditional Chinese body), and clean up branches after the merge is verified.
- **`/git-release`** — bump version files, distill the changelog in Traditional Chinese, tag, and publish the release page.

## Standalone

Off the main flow entirely.

- **`/wizard`** — when a procedure needs the **human's** hands (provisioning, credentials, CI secrets, a one-off migration), generate an interactive bash wizard that walks them through it. Steps the agent can do itself never go in a wizard.
- **`/wait-what`** — the agent's last message didn't land. Stop and make it re-pitch: context first, plain technical language, the project's vocabulary.
- **`/to-questionnaire`** — a decision you can't answer alone becomes a questionnaire for the one person who can. It grills the *send* (who, and what you need back), never the subject.
- **`/diagram`** — a diagram for a briefing, a tender, or an engineering doc, picked by audience. Its SVG colors come from **`/svg-palette`**, which it loads; reach for `/svg-palette` alone when any other SVG needs colors or a brand palette mapped in.
- **`/writing-for-agents`** — the reference for writing any document an agent consumes: skills, `CLAUDE.md`/`AGENTS.md`, pointed-at docs. Load it before writing or editing one.

## Vocabulary underneath

Reach for these when the **words**, not the process, are the problem.

- **`/domain-modeling`** — the project's domain language. Challenge a fuzzy term, split an overloaded one, record a hard-to-reverse decision as an ADR.
- **`/grilling`** — the interview primitive `/grill-with-docs` and `/wayfinder` both run.
