---
name: grill-with-docs
description: 窮追不捨的訪談，磨利一個計畫，並沿路留下紙本軌跡 — 術語表與 ADR。
disable-model-invocation: true
---

# Grill With Docs

Run a `/grilling` session against this codebase, driving `/domain-modeling` throughout.

The difference from bare `/grilling`: this one is **stateful**. What the interview settles gets written down, so the next session starts from the decision instead of re-litigating it.

## Step 0 — load the sub-skills

Two Skill tool calls, both mandatory, before the first question:

1. Call the Skill tool with `grilling` — mandatory; it defines the interview loop.
2. Call the Skill tool with `domain-modeling` — mandatory, as a separate call; it defines the artifacts.

Running the interview from memory of what those skills say is how their rules silently drop.

## During the interview

Respond in the session's language throughout, whatever language this file is written in.

Read `GLOSSARY.md` before the first question so the vocabulary you use is the project's, not invented. Read any ADRs covering the area being discussed — a question already settled by an ADR is a fact to look up, not a decision to ask.

When a question turns on **what a word means**, stop and run `/domain-modeling` on that term before continuing. A term it settles reaches `GLOSSARY.md` only through the already-true test in §After the interview; until then it waits as pending, overriding `/domain-modeling`'s inline write. An interview built on an overloaded word produces decisions that dissolve on contact with code.

## After the interview

When the frontier is empty, finish in one pass — summary, writes and commit, next hop — without waiting for a separate confirmation. This overrides `/grilling`'s completion wait inside this skill only: the commit is local, and a reply corrects it.

Sort each settled term by one test: is its definition already true in the current code?

- **Terms already true in the current code** — a new word for what exists, or sharper wording of a meaning the code already has → `GLOSSARY.md`, inline.
- **Terms not yet true** — a concept still to be built, or an existing term whose meaning changes once the work lands → **pending**. `GLOSSARY.md` is a current doc; the term rides in the spec's `## Terms` and lands with the change that makes it true.
- **Decisions** → `/domain-modeling`'s three-part ADR gate decides (loaded in Step 0). Pass → an ADR under `docs/adr/`, landing with the change that implements it. Fail → no file; the decision is **pending**, riding in the spec's `## Decisions` and then the landing PR's 設計決定. This skill defines no threshold of its own.

**A question-sized interview may legitimately end with zero files written.** Write only what the interview settled — never generate a paper trail to prove the session happened.

**Commit — mandatory, commit only.** Load the `/git-commit` skill via the Skill tool — mandatory — for the files this skill wrote. Nothing written → no commit.

Then report the summary, what was written, and the next step as **one hop tagged with its trigger**: anything pending → `/to-spec`, since once the conversation ends a pending item has no other home; also `/to-spec` (multi-session / UI surface) when a document must precede the build — more than one session of build, or a UI surface changes; `/implement` otherwise. Close with one line in the session's language saying that running the next hop is the confirmation, and replying instead changes anything.
