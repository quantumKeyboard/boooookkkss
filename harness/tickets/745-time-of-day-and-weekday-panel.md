---
id: 745
title: "Time of day and weekday panel"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [744]
features: [F-STA-04]
modules: [stats]
---

# 745 · Time of day and weekday panel

## Goal
24 hourly bars and weekday averages.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S2
- docs/modules/stats.md

## Tasks
- [ ] Bucket tests (spanning hours, midnight, DST), golden.

## Acceptance
- Shows when you read.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
