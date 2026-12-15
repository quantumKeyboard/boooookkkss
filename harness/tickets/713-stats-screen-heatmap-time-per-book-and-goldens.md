---
id: 713
title: "Stats screen: heatmap, time per book and goldens"
phase: 7
type: feature
status: in-progress
labels: [app, stats]
milestone: M7
blocked_by: [712]
features: [F-STA-03]
modules: [stats]
---

# 713 · Stats screen: heatmap, time per book and goldens

## Goal
Finish the page: yearly heatmap tile and time-per-book tile, empty state, goldens.

## Read first
- docs/design/VISUAL_SPEC.md 5.8
- packages/design_system HeatmapGrid, TimeBars

## Tasks
- [ ] Wide heatmap tile (title 'LAST 12 MONTHS', active-days count caption) and time-per-book tile with book titles from the library; both from `StatsSummary`; the empty state of a new install.
- [ ] Goldens: phone full, desktop full, empty (viewed and compared with VISUAL_SPEC 5.8). Widget test that a seeded year shows the right cell levels and the book order.

## Acceptance
- The page matches the spec; goldens approved.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Home's streak (not Phase 7).
