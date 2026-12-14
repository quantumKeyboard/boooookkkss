---
id: 510
title: "Notes & highlights sheet: lists that jump"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [507, 509]
features: [F-ANN-01, F-ANN-03]
modules: [annotations, reader, library]
---

# 510 · Notes & highlights sheet: lists that jump

## Goal
One sheet lists the book's highlights, notes and bookmarks (filter chips); a tap goes there. Book detail's Notes/Highlights rows open it.

## Read first
- docs/modules/annotations.md 'app'
- app/lib/features/detail/book_detail_screen.dart

## Tasks
- [x] Sheet with chips All · Highlights · Notes · Bookmarks, reading order, quote + note + location label (outline entry; PDF page).
- [x] Tap → `goTo(range.start)` and the sheet closes; from book detail it opens the reader there.
- [x] Widget tests: list contents per chip; tap jumps (controller position).

## Acceptance
- Widget tests pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
