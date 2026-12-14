---
id: 309
title: "Continuous scroll view (EPUB + PDF)"
phase: 3
type: feature
status: todo
labels: [reader, perf]
milestone: M3
blocked_by: [307, 308]
features: [F-RDR-01]
modules: [reader]
---

# 309 · Continuous scroll view (EPUB + PDF)

## Goal
The default reading view: a virtualised vertical list of cropped pages made of tiles.

## Read first
- docs/modules/reader.md
- docs/adr/0009-continuous-layout.md

## Tasks
- [ ] `ScrollReaderView`: lazy list of pages (estimated full height until the chapter table is known, then cropped; keep the anchor stable when estimates change).
- [ ] Fixed layout: pages scaled to fit width, chapter = page.
- [ ] Prefetch ±1 viewport; cancel tiles leaving the range.
- [ ] Report the top-of-screen anchor to the controller.
- [ ] Relayout on window resize (debounced).

## Acceptance
- Widget tests with a fake document: scrolling reports anchors in order; no gaps or overlaps between pages.
- Manual: scroll P&P and a PDF on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter run -d windows
```

## Out of scope
- Paged mode (T313); perf test (T317).
