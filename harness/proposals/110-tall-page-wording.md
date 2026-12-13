# Proposal 110 — FINAL wording made stale by ADR 0009 (non-blocking)

**Status:** APPLIED 2026-12-14 (owner approved): libreader.h comment, DESIGN §7.3 and §8.3 rule 1.

ADR 0009 rejects the tall-page continuous layout. Three FINAL texts still recommend it. Nothing is broken: no code
depends on the wording. Apply at the next phase transition, or with any allowed edit to these files.

| File | Now | Proposed |
|---|---|---|
| `native/libreader/include/libreader.h`, `lr_layout_params.page_height_pt` | `/* use a very large value for "tall page" continuous mode */` | `/* the viewport height; continuous scroll stacks pages (ADR 0009) */` |
| `docs/DESIGN.md` §7.3 | "Lay out EPUB with a very tall page height … If the spike fails, fall back …" | "Decided in ADR 0009: normal pagination at the viewport size plus a cached per-chapter page-offset table (first offset, content top, content bottom per page). Continuous scroll stacks pages cropped to their content." |
| `docs/DESIGN.md` §8.3 rule 1 | "Continuous-scroll tall-page layout → anchors map straight to scroll offsets." | "Anchors map to scroll offsets through the page-offset table (rule 2; ADR 0009)." |

Also related (needs a decision, not just wording): the chapter-text reference layout in `lr_text.c` is a 100,000 ×
100,000 pt tall page. For `.txt` books it costs 8.6–12.7 s per `lr_chapter_length` (ADR 0009, Consequences).
