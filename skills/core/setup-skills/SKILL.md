---
name: setup-skills
description: 為這個 repo 設定工程技能所需的組態 — 本機與遠端兩套議題追蹤器、領域文件位置、git 與 Penpot 護欄 hook，以及本機議題與真相地圖的 CI 檢查。初始化跑一次；重跑可調整追蹤器記錄或補裝、更新護欄，並清掉上游已退役的產物。
disable-model-invocation: true
---

# Setup Skills

Write the per-repo configuration the other skills assume. Prompt-driven, not a script: explore, present, confirm, then write.

Produces:

- `docs/agents/issue-tracker.md` — the routing criteria on top, then where 本機議題 and 遠端議題 live
- `docs/agents/domain.md` — where `GLOSSARY.md` and ADRs live, the collaboration mode, the capability-file shape, and the current-versus-history document classification
- An `## Agent skills` section in `CLAUDE.md` pointing at both
- Copies of `guard-git.sh` and `guard-secrets.sh` (plus `guard-penpot.sh` when the project uses Penpot) in `.claude/hooks/`, registered in `.claude/settings.json`
- On a local markdown tracker: `.github/workflows/issues-check.yml` and `.github/scripts/check-issues.sh`
- When the project has `docs/capabilities/`: `.github/workflows/truth-map-check.yml` and `.github/scripts/check-truth-map.sh`
- In private mode: entries in `.git/info/exclude`
- On a re-run: removal of 退役產物 the project still holds, per `retired.md` beside this `SKILL.md`

## 1. Explore

Read what exists. Assume nothing.

- `git remote -v` — GitHub? GitLab? No remote?
- `CLAUDE.md` / `AGENTS.md` at root — does either exist? Does either already have an `## Agent skills` section?
- `GLOSSARY.md`, `docs/adr/` — is a domain layer already here?
- `docs/agents/` — has this skill already run? Does `domain.md` carry the `## Capability 檔形狀` section, and does it still match `capability-shape.md` beside this `SKILL.md`? Does it carry the `## 現行文件與歷史文件` section, and does that still match `docs-classification.md`?
- `docs/issues/` or `.scratch/` — sign of a local-markdown issue convention; either counts, and an existing convention is recorded as found, never migrated
- `.claude/settings.json` and `.claude/hooks/` — hooks already registered? Which events and matchers? Are the guard copies present, and do they still match their source (Section E)?
- `.github/workflows/issues-check.yml` and `.github/scripts/check-issues.sh` — present, and do they still match their source (Section F)?
- `docs/capabilities/` — present? Then `.github/workflows/truth-map-check.yml` and `.github/scripts/check-truth-map.sh` — present, and do they still match their source (Section G)?
- Monorepo signals: `pnpm-workspace.yaml`, a `workspaces` field, populated `packages/*`
- `retired.md` beside this `SKILL.md` — does the project still hold any row's target (Section H)? Held means, by 類型: `檔案` — the file exists; `掛載` — `.claude/settings.json` has a hook entry running it; `exclude` — `.git/info/exclude` has that line, whether or not the file exists.

## 2. Present and ask

Summarise what is present and what is missing. Take the sections in order — one section, one answer, then the next. Lead each with the recommended answer so it can be accepted in a word. **A derived proposal is not an answer** — a GitHub remote proposes GitHub Issues, it does not settle Section A, and an existing `docs/agents/` does not settle it either. Only the five sections carrying their own skip condition go unasked: B without monorepo signals, C on a solo repo, F off a local markdown tracker, G without `docs/capabilities/`, H with no `retired.md` row found. Every other section collects a nod, re-runs included.

**Section A — Issue trackers.** Both trackers are recorded, never one instead of the other: a 本機議題 tracker, and a 遠端議題 tracker when the repo has a remote. `to-tickets`, `to-spec`, `wayfinder`, and `triage` route by the routing criteria at the top of `docs/agents/issue-tracker.md` (「分流判準」) and read from and write to the one it points at; they need to know whether to run `gh issue create`, `glab issue create`, write a file under `docs/issues/`, or follow something you describe.

Ask, leading with the proposal from what exploration found:

- **本機**: local markdown, one file per issue: `docs/issues/ISSUE-NNN-<slug>.md`, `NNN` three digits, current highest + 1, `<slug>` English kebab-case. An existing `.scratch/` convention is recorded as found.
- **遠端**: GitHub remote → GitHub Issues (`gh` CLI). GitLab remote → GitLab Issues (`glab` CLI). Anything else → ask for one paragraph of description and record it as prose. No remote → the 遠端 section says 「不存在」 and every skill falls back to 本機 only.

The routing criteria come from `issue-routing.md` in this skill folder, written by step 4; this skill never restates them.

A 本機議題 lives and dies on one branch: `/implement` deletes it when done, and Section F's CI check enforces that. Work that outlives the branch belongs in a 遠端議題, so the 遠端 section is where it goes; with no remote, say out loud that such work has no home yet.

**Section B — Domain docs.** Default to **single-context**: one `GLOSSARY.md` and one `docs/adr/` at the repo root. Write it without asking. Offer **multi-context** — a root `GLOSSARY-MAP.md` pointing at per-package `GLOSSARY.md` files — only when exploration found monorepo signals.

**Existing glossary migration.** When `CONTEXT.md` or `CONTEXT-MAP.md` exists, include its rename to `GLOSSARY.md` or `GLOSSARY-MAP.md` in the draft for step 3. Preserve contents, update map entries, domain configuration, navigation pointers and private exclusion paths. Tracked files use `git mv`; private files use a filesystem rename. If both old and new names exist, compare them and ask how to reconcile instead of overwriting either.

**Section C — Collaboration mode.** Ask: **does everyone committing to this repo use these skills?** Solo repos answer themselves — skip the question and record `shared`.

- **shared** (solo repo, or the whole team runs the skills): everything the skills write is committed. Current behaviour; nothing extra to set up.
- **private** (mixed-tooling team — teammates never opted into these skills): add `GLOSSARY.md`, `docs/agents/`, `docs/capabilities/`, `docs/03_architecture_design.md`, `docs/05_frontend_spec.md`, and `docs/mockup/` to **`.git/info/exclude`** — per-clone, never committed, invisible to teammates. Two things stay shared regardless: `docs/adr/` (decisions belong next to the code they constrain) and tracker issues (they live where the team already looks).

**Section D — Comment language.** What language code comments are written in. Skills that write or restyle comments (`refactor` among them) follow the project's *documented* conventions — this section does the documenting. Propose from what the existing comments already do; when the repo is silent, propose Traditional Chinese. The answer is **team truth**: comments ship with the code, so like `docs/adr/` it stays in the committed file in every mode — step 4 has the private-mode placement.

Record the reasoning in `domain.md` so future sessions apply it: a document only your tooling reads has no rot-detection loop. And a private file must not become a shadow copy of team truth — a fact teammates should read gets promoted into the committed `CLAUDE.md`/`AGENTS.md` or an ADR, never fixed by committing the private file.

**Section E — Guard hooks.** Two PreToolUse hooks on `Bash`, copied in from the luca-skills repo: `guard-git.sh` (blocks `git add -A`/`git add .`, force push, `git reset --hard` beyond HEAD, `--no-verify`, PR merges — merging is the user's button — and the three `/git-commit` rules a machine can check: branch commits with a verified version-only release exception, message via `-F` not `-m`, no trailers) and `guard-secrets.sh` (blocks `git commit` while a credential literal sits in the staged diff). Prose rules hold roughly 70% compliance; these red lines ride on exit code 2 instead. Propose both, one nod per hook.

A third, `guard-penpot.sh`, is a PreToolUse hook on the Penpot MCP tools: it blocks the `penpotUtils.findShape*` helpers and `export_shape` with a shape id, the calls that search the whole design file and freeze the browser tab, and its message gives the current-page and selection forms to use instead. Propose it when the project uses Penpot — its `CLAUDE.md` declares a Penpot file; otherwise ask the user once whether it does. It takes its own nod. `/frontend-spec` refuses to run without it.

- **Source**: resolve the luca-skills repo from this skill folder's link target (`(Get-Item <skill-dir> -Force).Target` — the repo root is two levels up); the files are `<repo>/hooks/<name>.sh`. Unresolvable → ask where the repo lives.
- **Copy byte-for-byte into `.claude/hooks/`**, never reference the repo by path: a copy that ages still runs the old guard, while a pointer to a moved repo guards nothing and says nothing. Their tests stay in luca-skills — the copy is verbatim, so a green source is a green copy.
- **Drift**: copies present but differing from source → show the diff, propose refreshing.
- **Register** each under `PreToolUse` in `.claude/settings.json` — matcher `Bash` for the git pair, `mcp__penpot__execute_code|mcp__penpot__export_shape` for `guard-penpot.sh` — as `bash "$CLAUDE_PROJECT_DIR/.claude/hooks/<name>.sh"`. Merge into whatever hooks structure exists — existing entries stay untouched.

Sections F and G are the CI checks; their details are in [CHECKS.md](CHECKS.md) — read it before asking either one.

- **F — Issues check.** Only when Section A settled on local markdown at `docs/issues/`; every other tracker skips it unasked, and a `.scratch/` tracker needs none (it is gitignored).
- **G — Truth map check.** Only when the project has `docs/capabilities/`; otherwise skip it unasked.

**Section H — Retired.** Each `retired.md` row whose target the project still holds: name the target, the version that retired it, and its 處理 column, one nod per row. Never remove one unasked — the project may have changed or reused it. A no to a row leaves it, and the report says it stays.

## 3. Confirm

Show a draft of every file to be written, every Section H removal, and the block to be added to `CLAUDE.md`. Let it be edited before anything lands on disk.

## 4. Write

Pick the file to edit: `CLAUDE.md` if it exists, else `AGENTS.md`, else ask which to create. Never create one when the other already exists.

**In private mode, the `## Agent skills` block goes into `CLAUDE.local.md` instead** — a committed file must not point at paths teammates' clones don't have. One line still goes into the committed `CLAUDE.md`/`AGENTS.md`: the comment-language convention. It documents the code, not the tooling, so it belongs where the code's readers look.

If an `## Agent skills` block is already there, update it in place. Do not touch the surrounding sections.

```markdown
## Agent skills

### Issue tracker

[one line]. See `docs/agents/issue-tracker.md`.

### Domain docs

[one line — "single-context" or "multi-context", and "shared" or "private"]. See `docs/agents/domain.md`.

### Comment language

[one line — e.g. "程式註解一律使用繁體中文"].
```

`docs/agents/domain.md` must record the collaboration mode and, in private mode, which paths are excluded — downstream skills read it to know whether their output is committed or personal.

Copy `capability-shape.md` and then `docs-classification.md` byte-for-byte into `docs/agents/domain.md`, one section each and last in that order, every run, whether or not `docs/capabilities/` exists yet. They are the one home of the capability-file shape and of the current-versus-history classification: the skills that write those documents read them there. The templates are target content, so they are written in Traditional Chinese like the generated docs, not in this skill's English. On a re-run, a section that differs from its source → show the diff, propose refreshing.

Copy `issue-routing.md` byte-for-byte as the first section of `docs/agents/issue-tracker.md`, every run: it is the one home of the routing criteria and the 交付段 rules. On a re-run, a section that differs from its source → show the diff, propose refreshing.

`docs/agents/issue-tracker.md` must record, concretely, in the two-section format: first the `## 分流判準` section above, then `## 本機` and `## 遠端`. Each of the two sections records the exact command to create an issue, the exact command to list open issues, how a blocking relationship is expressed, and where issue bodies live. Vague prose here makes every downstream skill guess.

- `## 本機` adds the file-name pattern, the next-number rule, and the lifecycle: delete the file when done.
- `## 遠端` with a remote names the host and adds the **non-closing reference form** — how a PR points at an issue without closing it on merge — taken from the host's official docs, never from memory. GitLab: write `Related to #N` in the merge request description with no closing keyword; the official docs' example `Closes #4, #6, Related to #5` marks #5 "as a related issue, but it's not closed automatically" (https://docs.gitlab.com/user/project/issues/managing_issues/, "Closing issues automatically"). GitHub: `Refs #N`, inferred from the docs (no closing keyword, unrun). Unverifiable form → record it as unverified.
- `## 遠端` with no remote reads 「不存在」, and nothing else.

Carry out each Section H row that got its nod, as its 處理 column says: a `檔案` target is deleted, a `掛載` target loses only that hook entry from `.claude/settings.json`, an `exclude` target loses only that line.

## 5. Done

Say which skills now read these files, and that `docs/agents/*.md` can be hand-edited later — re-running this skill is for adjusting the tracker records or refreshing the guard-hook, issues-check and truth-map-check copies and the capability-file shape and document classification, and for clearing 退役產物.

After installing Section F, tell the user that `issues-check` blocks merging only once they mark it required in the repo's branch protection settings. That switch is theirs to flip.

After installing Section G, tell the user the same of `truth-map-check`: it blocks merging only once they mark it required, and until then its red list is a to-do, not a gate.
