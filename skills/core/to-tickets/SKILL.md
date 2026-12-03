---
name: to-tickets
description: 把計畫、規格或對話切成一張張曳光彈票，每張都標明自己的阻塞邊。
disable-model-invocation: true
---

# To Tickets

Split the work into tickets an agent can pick up cold, one per session.

The issue tracker was configured by `/setup-skills` — read `docs/agents/issue-tracker.md` for the exact create command and how blocking edges are expressed. If it is missing, tell the user to run `/setup-skills` first; resume after the tracker is configured.

## Tracer bullets, not layers

Every ticket is a **vertical slice**: something observably works when it is done. Never "add the database schema", "add the API layer", "add the UI" — three tickets, and nothing works until all three land, so nothing can be reviewed or reverted independently.

The first ticket is the **tracer bullet**: the thinnest path that runs end to end. It is allowed to be embarrassing — one hardcoded case, no error handling. Its job is to prove the seams line up. Everything after it widens that path.

## Sizing

One ticket = one fresh context window. If it needs more, split it. If three of them are one-liners, merge them.

The test for a good ticket: **could an agent that has never seen this conversation do it from the ticket alone?** If it needs the conversation, the ticket is underspecified.

## Blocking edges

Each ticket names what must be done before it. Real dependencies only — "B needs the type A defines" is an edge; "B feels like it comes after A" is not. Invented edges serialise work that could have run in parallel.

On 遠端議題 these become native blocking links, so any ticket with cleared blockers can be grabbed. On 本機議題 they are a `Blocked by:` line, worked blockers-first by hand.

## Ticket shape

```markdown
# <verb the outcome: "Persist sessions to Postgres">

## Done when
Observable conditions. Someone else must be able to check these without
reading the implementation.

## Context
The one paragraph of background needed to start. Link the spec, do not
restate it.

## Blocked by
#12, #14 on 遠端議題. On 本機議題, the `Blocked by: <file>` line (or `Blocked by: none`) in the form the target's tracker file prescribes.

## Notes
Traps, decided-against alternatives, the seam to test at.
```

### Tickets that build a board

A ticket that builds against boards writes the look as **observable** Done-when lines — which elements a state shows, Mobile collapsing to one column — never "matches the board": the reviewer gate in `/run-queue` needs a seam it can check. On a 本機議題 ticket, its Notes also carry the board export of each board it cites:

```markdown
Board exports (frozen when this ticket was published; the board in the
design master wins where they differ), relative to
`git rev-parse --git-common-dir`:
- `board-exports/Dashboard · Empty · Mobile.png`
Export missing on this machine → build from Done when and the `05` page
section, and say "board export missing, not compared to the design" in
your report.
```

A 遠端議題 ticket names the board only — the image stays local.

## Rules

- **Do not triage these.** They are already agent-ready. `/triage` is for issues that arrived from outside.
- **Show the full set before publishing** — the sizing and the edges are much easier to judge as a list than one at a time. Let the user edit, then publish: the publishing commit is the approval `/run-queue` checks for.
- **Cite truth by name.** When `/to-architecture` or `/frontend-spec` ran, a ticket names the `docs/03_architecture_design.md` section, the `docs/05_frontend_spec.md` page, or the board (`<page> · <State> · <Desktop|Mobile>`, with the real `Desktop` or `Mobile`) it builds against. A ticket that builds an ADR's decision names the ADR by file name. The documents ride the feature branch and merge with the code — a ticket that restates them is a second copy that drifts. The one exception is the board export path above: a frozen reference that names the board it came from, never a copy of the truth.
- **Every cited board export exists before publishing.** Check each path under `$(git rev-parse --git-common-dir)/board-exports/`. One missing → stop, name the page, and ask the user to re-export it through `/frontend-spec`.

## Route

Before publishing, propose 本機議題 or 遠端議題 with a one-line reason, judged by the criteria at the top of `docs/agents/issue-tracker.md` — the criteria live there only. The user confirms once, and the whole set goes to that one side — no second prompt. A ticket stays on the same side as its spec: spec already on the remote → tickets go remote, skip the proposal. No remote recorded → local only, skip the proposal.

## Finish

Publish on the side Route chose. On a local markdown tracker, publishing is writing the files **and** committing them; an uncommitted ticket is still a draft.

**Commit — mandatory, commit only.** Load the `/git-commit` skill via the Skill tool — mandatory — for the files this skill wrote. Nothing written → no commit.

Report the URLs or paths and the blocking graph, and say: run `/implement` per ticket, **`/clear`ing context between each one** — each ticket is self-contained, so the last one's context is disposable.
