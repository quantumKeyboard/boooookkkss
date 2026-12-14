---
id: 412
title: "Book detail screen"
phase: 4
type: feature
status: done
labels: [app, library]
milestone: M4
blocked_by: [410]
features: [F-LIB-05]
modules: [library, design_system]
---

# 412 · Book detail screen

## Goal
The detail screen of VISUAL_SPEC §5.3 over real data, with the Hero transition.

## Read first
- docs/modules/library.md 'Book detail'
- docs/design/VISUAL_SPEC.md §5.3
- docs/DESIGN.md §4.3

## Tasks
- [x] Tests first. Route /book/:bookId; hero gradient from dominantColor (tealDeep fallback); Hero from the grid cover; title/author caps; Continue → reader; PROGRESS block with GradientProgressBar, 'Not started' / 'N % read' and the Phase 7 placeholder line; WHERE YOU LEFT OFF 'No recap yet'; disabled link rows for Notes, Highlights, Vocab; phone and desktop (640 column) layouts.
- [x] No page count shown (proposal 317). A cloud-only book shows 'Not on this device' instead of Continue.
- [x] Goldens: detail with a coloured cover, detail with the fallback.

## Acceptance
- Opening a book from the grid shows its detail; Continue opens the reader at the saved position.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Reading sessions, recap, notes (later phases).
