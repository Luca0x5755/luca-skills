# Diagram Style Rules

Numbers researched from Taiwanese presentation practice (PixelCake scenario
tables, BFA projector measurements, PowerPoint canvas specs) plus house rules
derived from them — house rules are marked.

The Canvas section, Type's size table with its venue tiers, and the ~15-node
split are the **投影片圖** rules. A **文件圖** swaps those three for its own
section further down; every other rule applies to both classes. The executive
one-pager is a 投影片圖 genre; the capability stack and the target
architecture map take their class's sizes.

## Canvas (SVG, 投影片圖)

- viewBox `0 0 1920 1080` — PowerPoint 16:9 at 96 DPI. Full-page diagrams use
  it whole; diagrams sharing a slide with a title bar use `0 0 1760 880`.
- Content inset **72px** from every edge (0.5-inch safe margin).
- **Bottom third is a no-go zone for key content** — back rows lose it behind
  front rows' heads (BFA projector finding). Legends and footnotes may live
  there; conclusions may not. (Banded one-pagers are exempt — see their
  section.)
- Raster export, when asked: 2× (3840×2160). PowerPoint 2016+ inserts SVG
  natively — prefer handing over the SVG.

## SVG drawing order

1. **Skeleton before ink.** Declare the layout first — rows/bands or grid, and
   the one message each band carries — then draw into it. Never draw first and
   rearrange after.
2. **Editable means structured**: text stays `<text>` (never converted to
   paths), each band or logical group gets its own `<g id="...">`, shapes are
   simple geometry (`rect`/`circle`/`line`). A glyph, where the genre expects
   one, is assembled from at most ~4 such primitives — never freehand `path`
   data.
3. **Anchor the look with one style idiom per diagram**: architecture blocks
   and stacks → "clean consulting slide style — white cards, thin rules";
   executive one-pager → "IBM consulting infographic style". One anchor buys
   more consistency than ten adjectives; colors still come from
   `/svg-palette`, never from the idiom.

## Color and light-first grammar

All color decisions come from the `/svg-palette` skill: roles, the
**Light-first** rule (white cards, reading spine, accent on thin carriers),
semantic encodings, override mapping. Layout-side additions:

- The reading spine anchors flush left: rail labels or header rows carry the
  read; everything else is white cards and pale tiers.
- A verdict/priority block is a white card with an accent edge strip and
  accent title text, not an accent-filled banner.

Two palette rules restated because they kill diagrams when missed:

- White ground, dark text. Light-gray text dies on projectors.
- One accent per diagram — the single thing the audience must see.

## Type

- Font stack, everywhere text appears (SVG `font-family`, Mermaid override):
  `"Noto Sans TC","Microsoft JhengHei","微軟正黑體","PingFang TC",sans-serif`
- Sizes on the 1920×1080 canvas, meeting-room tier (the default — stricter than
  screen-share, so it degrades safely). Large-venue asks +25%.

| Element | Size |
| --- | --- |
| Diagram title | 44px |
| Node/bar labels | 32px (never below 24px) |
| Edge labels, legend | 24px |

- Node labels: **≤8 Chinese characters or ≤4 English words, max 2 lines**
  (house rule, derived from label size × node width).
- One diagram, one message. **More than ~15 nodes → split** by layer or by
  domain into two diagrams.

## Mermaid init

Mermaid's default font has no CJK and 16px is too small projected. Prepend:

```
%%{init: {"themeVariables": {
  "fontFamily": "\"Noto Sans TC\",\"Microsoft JhengHei\",\"PingFang TC\",sans-serif",
  "fontSize": "18px"
}}}%%
```

(Mermaid scales its canvas to fit the container, so sizes are not comparable
to the SVG tiers — 18px is the meeting-room default; bump to 20px for large
venues.)

## Document diagram (文件圖)

An SVG embedded in a repo `.md` and read scrolling on a desktop screen.
GitHub scales the image to its column: 838px on a repo's front page at desktop
width. Drawn at that width, the sizes in the table are the sizes the reader
sees.

- viewBox width **840**; height grows with the content.
- Content inset **24px** from every edge.
- Key content may sit anywhere — a scrolling reader has no back row.
- One diagram, one message, with no node-count cap: a long flow is one
  message when it reads top-down. Type's node-label length cap still holds.
- Desktop is the target; a phone shrinks the column to ~40% and no size rule
  survives that.

| Element | Size |
| --- | --- |
| Diagram title | 28px |
| Node labels | 16px |
| Sub-lines, edge labels, legend | 14px (floor) |

## Executive one-pager

The densest genre — a pitch poster read on screen or as a handout, not across
a meeting room. It trades the projection type tiers for density; this is a
genre exception, and the bottom-third rule does not apply (bands fill the
page, the bottom band carries the conclusions).

| Element | Size |
| --- | --- |
| Title — the message itself | 40px |
| Band label (left rail) | 28px |
| Cell title | 24px |
| Cell body / takeaway | 20px, floor 18px |

- **The title states the conclusion, not the topic**: 「AI 平台三層本期須拍板」,
  never 「AI 平台評估總覽」. If the title works as a section heading in a
  report, it is not done.
- **Left rail is the reading spine**: one dark label block per band, flush
  left; band content sits right of the rail, left-aligned across bands.
- **Cell anatomy**: glyph + colored title + 1–3 short sub-lines; 4–6 cells per
  band. A band may close with one takeaway line (代表價值：…).
- **Parallel domains take categorical hues.** A band enumerating peer domains
  (capability pillars, product families) is `/svg-palette`'s categorical case:
  each domain gets its own hue, and the cell's title, glyph, and highlighted
  numbers wear it. Single-thread bands keep the monochrome ramp. This is
  still light-first — the hues ride thin carriers (title, glyph, numbers),
  never block fills; the genre's exception is density only, not color.
- **Hub-and-spoke** may replace a band's grid when the story has a center — a
  platform or agent with radiating capabilities.
- **No methodology prose on the poster.** One footnote line at most; caveats,
  formulas, and sources live in the report the poster references.

## Capability tech stack (能力層技術堆疊)

The stack for 技術主管: rows are capability layers (e.g. 應用 → 服務 → 基礎),
each row naming the products that realize it. Layers are pale tiers
(`primary-5..3`, `ink` text); each layer wears one sourcing badge
(自建／商用／混合) per `/svg-palette`'s semantic badges. It differs from the
engineers' tech stack by granularity: capabilities and product names, never
internal components or protocols.

## Target architecture map (目標架構圖，四域)

The business-facing stack for 主管: building blocks (ABB), never products —
a block says what the capability is, not what it is bought as. Read as
domain bands top-down.

**Core skeleton** (every instance has these):

- Four domain bands, top-down: 業務 → 應用 → 資料 → 技術. Left rail carries
  one dark label block per band (the reading spine, same as the one-pager).
- Cards follow the light-first grammar above; color appears only in
  badges, the rail, and the sidebar.
- Every card wears one **gap-disposition badge** (新增／演進／保留／汰換) —
  vocabulary and colors from `/svg-palette`'s semantic badges. The legend
  lists all four terms.
- 第一優先 marking: `accent` edge strip on the card (one per diagram — the
  accent rule holds).

**Optional parts** (add only when the case has the concern):

- Cross-cutting sidebar (right column) — governance/security concerns that
  span all bands.
- Standards catalog band (bottom) — the open interfaces each domain boundary
  is pinned to.
- Footer line mapping capabilities to the roadmap/Gantt.

## Per-diagram checklist

Before delivering, every diagram has:

1. Title (what + scope, e.g. 「訂單系統 目標架構 2026Q4」)
2. Legend — whenever more than one color role or line style carries meaning
3. Date or version — a 文件圖 skips it; git versions it
4. 基準/目標 tag when the diagram depicts either state
5. No unresolved `?` marks

An SVG also passes these on its render (SKILL.md §4):

6. Every text stands clear of other text, lines, and arrowheads
7. Every edge routes around the nodes it does not connect
8. Every text sits fully inside its own box
9. Every frame hugs its contents — no empty strip inside it wider than the
   gap between its cards
10. Density is even — matching gaps (card to card, card to arrow) in
    adjacent regions stay within about 2× of each other
