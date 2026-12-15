---
id: 750
title: "Heatmap drill-down and time-per-book range"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [749]
features: [F-STA-04]
modules: [stats, design_system]
---

# 750 · Heatmap drill-down and time-per-book range

## Goal
`HeatmapGrid.onCellTap` (optional, compatible), day sessions sheet, Time per book show all and range toggle.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S8, S9
- docs/modules/stats.md
- docs/modules/design_system.md

## Tasks
- [ ] Component and sheet tests.

## Acceptance
- Tapping a day lists its sessions.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
