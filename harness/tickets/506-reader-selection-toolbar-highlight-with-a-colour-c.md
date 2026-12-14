---
id: 506
title: "Reader: selection toolbar, highlight with a colour, copy, edit and delete"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [505]
features: [F-ANN-01]
modules: [annotations, reader]
---

# 506 · Reader: selection toolbar, highlight with a colour, copy, edit and delete

## Goal
From a selection: pick a colour to highlight, or copy. Tap a highlight to change its colour or delete it.

## Read first
- docs/modules/annotations.md 'app'

## Tasks
- [x] Toolbar near the selection (theme surface): five colour dots · Note · Copy (· Delete for an existing highlight).
- [x] Highlight saves `rangeWithContext` from the chapter text; copy puts the display text on the clipboard.
- [x] Widget tests: select → yellow → stored and painted; tap it → green → updated; delete → gone; copy → clipboard.

## Acceptance
- Widget tests pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Dictionary (Phase 6).
