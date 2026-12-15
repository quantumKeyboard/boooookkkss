---
id: 517
title: "Gate fixes: mid-frame scroll ticks and stale-layout page text"
phase: 5
type: bug
status: in-progress
labels: [app, annotations, reader]
milestone: M5
blocked_by: []
features: [F-ANN-01]
modules: [annotations, reader]
---

# 517 · Gate fixes: mid-frame scroll ticks and stale-layout page text

## Goal
Two defects the M5 gate found in the real app:
1. `pdf_dark_theme_test` (Windows): "Build scheduled during frame". A scroll notification sent during layout (the
   relayout after a theme change) ticked the reader's `_pagesMoved`, and `SelectionHandles` called setState mid-frame.
2. `annotations_test` (emulator): an uncaught `ReaderException(range): lr_page_text_get: page 77 out of range [0, 70)`.
   The keyboard for the note sheet relays the book out; work started for the old layout (the scroll view's position
   report, a chapter's page table, the bookmark lookup when the chrome shows, jumps, page turns, search-hit boxes)
   asked for pages the engine no longer has, and nothing caught the failure.

## Tasks
- [x] `PagesMoved` (selection_layer.dart): a tick during a frame is delivered after it; test red → green.
- [x] Stale-layout failures dropped in `_reportTop`, `_loadChapter`, `_loadPageSize`, both views' `_resolveJump`, the
      paged `_turn`, `_refreshBookmark` and `hitBoxes`. `PageGeometry.pageText` no longer keeps a failed fetch.
      Regression test with the fake failing page text (scroll: red → green; paged added after the fix).
- [x] Both integration files green again (Windows and the emulator).

## Acceptance
- The gate passes.

## Verify
```bash
bash scripts/verify.sh --changed
```
