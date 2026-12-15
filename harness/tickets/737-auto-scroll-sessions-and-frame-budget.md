---
id: 737
title: "Auto-scroll, sessions and frame budget"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [736]
features: [F-RDR-09]
modules: [reader, stats]
---

# 737 · Auto-scroll, sessions and frame budget

## Goal
Auto-scroll counts as reading, bounded by the 10-minute stop; recorder test of the idle stop; the 30 s profile scroll test with auto-scroll on.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3, risk 4 and 5
- docs/modules/reader.md
- docs/modules/stats.md

## Tasks
- [ ] Recorder test with a fake clock; extend `scroll_perf_test.dart` or add `autoscroll_perf_test.dart`; budget worst frame 32 ms and tile cache under its cap.

## Acceptance
- Budgets met; numbers in PROGRESS.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
