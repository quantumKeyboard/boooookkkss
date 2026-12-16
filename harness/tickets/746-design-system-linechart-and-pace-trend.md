---
id: 746
title: "design_system: LineChart and pace trend"
phase: 7
type: feature
status: done
labels: [polish, design_system]
milestone: M7d
blocked_by: [745]
features: [F-STA-04]
modules: [design_system, stats]
---

# 746 · design_system: LineChart and pace trend

## Goal
Line/sparkline component and the pages-per-hour trend panel.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S3
- docs/modules/design_system.md
- docs/modules/stats.md

## Tasks
- [x] Painter goldens; gap and one-point cases.

## Acceptance
- Handles gaps and one point.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
