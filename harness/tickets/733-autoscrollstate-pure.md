---
id: 733
title: "AutoScrollState (pure)"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [732]
features: [F-RDR-09]
modules: [reader]
---

# 733 · AutoScrollState (pure)

## Goal
A pure state machine with injected time: start, 7 speed steps, pause on input, resume 1.5 s after the last input, hold while a sheet/chrome is open, end-of-book stop, 10-minute no-input stop.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3
- docs/modules/reader.md

## Tasks
- [ ] Table tests with a fake clock for each rule, then implement `reader/auto_scroll.dart`.

## Acceptance
- All rules covered by tests.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
