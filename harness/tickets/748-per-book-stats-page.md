---
id: 748
title: "Per-book stats page"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [747]
features: [F-STA-05]
modules: [stats, detail]
---

# 748 · Per-book stats page

## Goal
Opened from the detail 'Reading stats ›' and from a Time-per-book bar: totals, sessions, first/last read, pace, finish estimate, per-day bars.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S6
- docs/modules/stats.md

## Tasks
- [ ] Provider and widget tests, golden.

## Acceptance
- A book shows its own numbers.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
