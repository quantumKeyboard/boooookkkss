---
id: 608
title: "Lookup triggers: double-click and the toolbar's Look up"
phase: 6
type: feature
status: done
labels: [app, reader, annotations]
milestone: M6
blocked_by: [607]
features: [F-VOC-02]
modules: [reader, dictionary]
---

# 608 · Lookup triggers: double-click and the toolbar's Look up

## Goal
Double-clicking a word (mouse) or tapping Look up in the selection toolbar opens the popup for it.

## Read first
- docs/modules/dictionary.md 'app: lookup popup' (triggers)
- app/lib/features/annotations/selection_layer.dart
- app/lib/features/annotations/selection_toolbar.dart
- app/lib/features/annotations/selection.dart (wordAt)

## Tasks
- [x] Mouse double-click detected from pointer events (two primary-button downs within the platform double-click time and 4 dp), never through a `DoubleTapGestureRecognizer`, so single clicks and drags are not delayed. It selects the word (existing selection) and opens the popup.
- [x] The toolbar gains **Look up** for a one-word selection of at most 40 letters (desktop and touch): a long-press selects the word as in Phase 5; Look up opens the popup. Existing toolbar tests keep passing; the order five colour dots, Note, Copy is unchanged.
- [x] Widget tests: double-click opens the popup for the right word; a drag does not; a single click is not delayed (timing test); Look up hidden for multi-word and long selections; works in scroll and paged mode.

## Acceptance
- F-VOC-02 step 1 holds in widget tests (double-click / Look up opens the popup).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Saving (609).
