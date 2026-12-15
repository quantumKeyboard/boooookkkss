---
id: 710
title: "Book detail: reading sessions sheet"
phase: 7
type: feature
status: in-progress
labels: [app, stats, detail]
milestone: M7
blocked_by: [706, 709]
features: [F-STA-01]
modules: [stats, library]
---

# 710 · Book detail: reading sessions sheet

## Goal
A 'Reading sessions ›' link row (DESIGN 4.3) opens a sheet with the book's sessions.

## Read first
- docs/modules/stats.md 'Book detail'
- app/lib/features/detail/book_detail_screen.dart and the Notes sheet (`showReaderSheet`, `aboveShell`)
- docs/design/VISUAL_SPEC.md 5.3

## Tasks
- [ ] Link row in the detail's link list (before Notes), sheet above the shell: header with total active time and session count; rows 'Tue 15 Dec, 21:40 · 32 min · 14 pages' (pages = charsRead / 1,500, one decimal under 10); empty state 'No sessions yet'.
- [ ] Widget tests: rows and totals, order, empty state, desktop and phone width; a golden of the sheet (viewed).

## Acceptance
- The row opens the sheet; sessions of other devices are included.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Editing or deleting sessions.
