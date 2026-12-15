---
id: 525
title: "One-chapter books reopen in ~940 ms (budget 400 ms)"
phase: 5
type: bug
status: blocked
labels: [reader, perf, owner]
milestone: M5
blocked_by: []
features: [F-RDR-01]
modules: [libreader, reader]
---

# 525 · One-chapter books reopen in ~940 ms (budget 400 ms)

Found by T521 (profile, Windows). `fixtures/one-chapter.epub` (P&P as one 733k-unit chapter) reopens on its cached
layout in **939 ms without highlights** (952 ms with 50); P&P takes 301–328 ms. Annotations are not the cause.

## Likely cost (T503's numbers; not profiled per step)
- open ≈ 160 ms (P&P's figure; not measured for this book)
- `lr_layout` 113 ms
- building the chapter text 312 ms: the reference layout at 100000 pt
- the first `pageText` after a layout re-counts the chapter: 194–263 ms

## Options (owner decision; touches libreader, a FINAL contract)
1. Persist a chapter's text, or its count table, per signature in the layout cache, so a cached reopen skips the
   reference layout.
2. Show the first page's tiles before locating the anchor's glyph (locate by page table first, refine after).
3. Accept a longer budget for books with giant chapters (DESIGN §12 says 400 ms).

Blocked until the owner picks one. Not an M5 blocker: it was this slow before Phase 5.
