---
id: 716
title: "Reader tap rules as a pure function"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7a
blocked_by: []
features: []
modules: [reader]
---

# 716 · Reader tap rules as a pure function

## Goal
Extract the tap decision into `readerTapAction(kind, buttons, x, width, state)` with unchanged behaviour for touch.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A1
- app/lib/features/reader/reader_screen.dart (onTapUp)
- docs/modules/reader.md

## Tasks
- [ ] Write a table test of every case (touch thirds, selection clear, highlight, vocab underline), then extract the function into `reader/reader_tap.dart`.
- [ ] `reader_screen.dart` calls it; existing reader widget tests pass untouched.

## Acceptance
- Every current tap outcome is covered by the table test; no existing reader test changed.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
