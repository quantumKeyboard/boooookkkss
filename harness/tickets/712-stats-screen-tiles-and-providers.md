---
id: 712
title: "Stats screen: tiles and providers"
phase: 7
type: feature
status: in-progress
labels: [app, stats]
milestone: M7
blocked_by: [705, 706, 711]
features: [F-STA-03]
modules: [stats]
---

# 712 · Stats screen: tiles and providers

## Goal
Replace the Stats placeholder with the top bar and the four StatTiles over `statsSummaryProvider`.

## Read first
- docs/modules/stats.md 'Stats screen'
- docs/design/VISUAL_SPEC.md 5.1, 5.8
- app/lib/features/stats/stats_screen.dart, app/lib/features/vault (a finished screen as a model)

## Tasks
- [ ] `statsSummaryProvider` (sessions + progress of every book + `clockProvider`), recomputed when sessions change and at local midnight.
- [ ] `StatsScreen`: top bar, the 2-column (phone) / 4-column (desktop, max 1080) tile grid with Streak (caption 'Longest N'), Time this week, Books finished, Pages per hour. Formats: '3 h 20 m', '0 m', em dash for no data.
- [ ] Widget tests for numbers and layouts at phone and desktop widths; no hex colours.

## Acceptance
- Tiles show the numbers of a seeded database.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Heatmap and bars (713).
