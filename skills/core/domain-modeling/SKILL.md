---
name: domain-modeling
description: 建立並磨利一個專案的領域語言 — 挑戰模糊術語、拆開超載的詞、把難以回頭的決策寫成 ADR。當討論程式庫術語、直接撰寫或編輯 GLOSSARY.md 或 ADR、命名含糊、或同一個詞在不同地方意思不同時使用。
---

# Domain Modeling

The active discipline of keeping the project's words precise. Merely *reading* `GLOSSARY.md` for vocabulary is not this skill — that is a one-line lookup. This skill is for when the words themselves need work.

## The three artifacts

**`GLOSSARY.md`** — the glossary, **and nothing else**. No implementation details, decisions, or todos — anything else here gets read as current reality by every downstream agent. One entry per domain term:

```markdown
**Session**:
A single authenticated period for one user, bounded by login and expiry. Holds no
request state.
_Avoid_: connection, login (a login is the event that starts a Session)
```

The `_Avoid_` line is the load-bearing part. A glossary that only says what a word means does not stop the wrong word being used.

**`docs/adr/NNNN-<slug>.md`** — one decision per file. **A decision earns an ADR only when all three are true:**

1. **Hard to reverse** — changing your mind later means reworking what was built on it.
2. **Surprising without context** — a future reader would ask "why on earth is it done this way?"
3. **A real trade-off** — an alternative was genuinely considered and rejected.

Any of the three missing → no ADR file. An ADR per preference is noise that buries the three that matter.

Whenever the target's `docs/agents/domain.md` has a 現行文件與歷史文件 section, read it before writing `GLOSSARY.md` or an ADR; it classifies what a current doc may say.

Title states the decision, not the topic: `0007-sessions-expire-after-30-days`, never `0007-session-handling`. Body covers what was decided, what was rejected, and why. No status line and no template ceremony.

**An ADR lands in the same PR as the change that implements it**, so an ADR on the main line is in force by being there. Until it lands, the open ticket that builds it is what marks it unbuilt. A proposal dropped before landing is deleted, never kept as a rejected ADR.

**An ADR states only the decision still in force.** When a later decision overrides one, in the same change that lands the override:

- **Fully overridden** → delete the old ADR. The new ADR lists the old approach under its rejected alternatives — the approach and why it loses — and carries over any still-useful context.
- **Partly overridden** → rewrite the old ADR in place so only the surviving decision remains, and list the dropped part under the new ADR's rejected alternatives.

Update every reference to a deleted or rewritten ADR; the old text lives in git.

**A decision that fails the gate gets no file.** Its reason rides in the 設計決定 section of the PR that lands it.

**An existing ADR that no longer passes the gate is a candidate for deletion.** Re-judge it when the work reopens or changes its decision; reading it, or a mechanical edit such as a reference update, leaves it as it stands. Deletion is the user's call — with no user to ask, report the candidate and keep the file. The reason rides in the 設計決定 section of the PR that deletes it.

## Sharpening a term

**Test for overload.** Grep the term across the codebase and docs. If it names three different things, it is doing three jobs — split it. "Account" that means the billing entity, the login identity, and the org is three terms wearing one word.

**Test for emptiness.** Ask what the term *excludes*. A term that excludes nothing is decoration. "Manager", "handler", "service", "data" usually fail this.

**Stress with scenarios.** Push edge cases at the definition until it breaks: what happens on a refund? A partial one? Two at once? The definition that survives is the one to write down.

**Prefer the word the users already say.** Inventing vocabulary buys precision at the cost of every future conversation.

## Rules

- Update `GLOSSARY.md` **inline, during the work** — not in a cleanup pass afterwards. A glossary written at the end is a glossary written from memory. Inline covers terms already true in the current code; a term not yet true — a concept still to be built, or a meaning that changes once the work lands — waits in the spec's `## Terms` and lands with the change that makes it true.
- One ADR per decision. Never batch.
- Create files lazily. A session that settles nothing durable writes nothing.
- Renaming a term means renaming it in the code too, in the same change. A glossary the code disagrees with is worse than no glossary.
- Record flagged ambiguities you could not resolve at the bottom of `GLOSSARY.md`, with what would settle them. An open question written down beats a false definition.
