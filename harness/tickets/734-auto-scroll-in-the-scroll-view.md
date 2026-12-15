---
id: 734
title: "Auto-scroll in the scroll view"
phase: 7
type: feature
status: done
labels: [polish, reader]
milestone: M7c
blocked_by: [733]
features: [F-RDR-09]
modules: [reader]
---

# 734 · Auto-scroll in the scroll view

## Goal
A `Ticker` driving `jumpTo(offset + v*dt)` in `ScrollReaderView`, an additive `ReaderNavigation` hook, pause hooks from pointer/key/wheel/selection.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3
- docs/modules/reader.md

## Tasks
- [x] Widget test with `tester.pump(Duration)`: offset advances proportionally, stops at the end, pauses on input.
- [x] Additive note in `docs/modules/reader.md`.

## Acceptance
- Scrolling advances smoothly and pauses on input.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
