---
id: 411
title: "Pull-out interaction"
phase: 4
type: feature
status: done
labels: [app, library]
milestone: M4
blocked_by: [410]
features: [F-LIB-04]
modules: [library]
---

# 411 · Pull-out interaction

## Goal
PullOutCover per docs/modules/library.md 'Pull-out'.

## Read first
- docs/modules/library.md
- docs/DESIGN.md §4.2
- packages/design_system/lib/src/components/cover_card.dart

## Tasks
- [x] Tests first with FakeAsync/TestGesture: mouse hover 1.3 s lifts, leaving earlier or later cancels; touch hold 1.3 s lifts and fires the haptic (mock the platform channel), release cancels, drag after the pull opens, tap opens; reduce-motion makes the lift instant; dispose cancels timers.
- [x] PullOutCover wired into the grid (CoverCard.lifted); opens the detail screen on open.
- [x] Respect scrolling: a vertical scroll before the hold completes must cancel the hold.

## Acceptance
- All the behaviours above under test; on Windows `flutter run` the cover rises after 1.3 s of hover (looked at, noted in PROGRESS).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- A custom haptic pattern.
