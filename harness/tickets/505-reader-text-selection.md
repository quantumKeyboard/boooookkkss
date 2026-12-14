---
id: 505
title: "Reader: text selection"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [504]
features: [F-ANN-01]
modules: [annotations, reader]
---

# 505 · Reader: text selection

## Goal
Select text in the reader: mouse drag on desktop, long press + drag + handles on touch, across pages and chapters.

## Read first
- docs/modules/annotations.md 'app'
- app/lib/features/reader/scroll_reader_view.dart, paged_reader_view.dart

## Tasks
- [x] Map a pointer to the nearest glyph of the page under it (page text, crop and scale); a selection is (start anchor, end anchor).
- [x] Desktop: press-drag selects, shift-click extends, Escape clears; centre/edge taps keep working.
- [x] Touch: long press selects the word, dragging extends; two handles adjust it; scrolling still works.
- [x] Widget tests: drag selects the expected chapter-text range; long press selects a word; handles move the ends.

## Acceptance
- Widget tests pass; selection checked by hand on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Auto-scroll while dragging at the screen edge (later polish).
