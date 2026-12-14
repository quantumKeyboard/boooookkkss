---
id: 507
title: "Reader: notes"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [506]
features: [F-ANN-01]
modules: [annotations, reader]
---

# 507 · Reader: notes

## Goal
Add, edit and delete a note on a highlight (or on a new selection).

## Read first
- docs/modules/annotations.md 'app'

## Tasks
- [x] Note editor in a reader sheet (multi-line, Save / Cancel); saving a non-blank note makes the annotation `note`, a blank one turns it back into a highlight.
- [x] Tap a note's highlight → toolbar shows its note text and Edit.
- [x] Widget tests: add a note, reopen the reader (new provider container on the same DB) → note still there; edit; clear.

## Acceptance
- Widget tests pass; F-ANN-01 checked end to end in 512's integration test.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
