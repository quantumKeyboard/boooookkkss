---
id: 711
title: "design_system: HeatmapGrid and TimeBars"
phase: 7
type: feature
status: in-progress
labels: [design-system, stats]
milestone: M7
blocked_by: []
features: [F-STA-03]
modules: [design_system, stats]
---

# 711 · design_system: HeatmapGrid and TimeBars

## Goal
The two drawn parts of the Stats page, as reusable components with goldens.

## Read first
- docs/design/VISUAL_SPEC.md 5.8 and 3.10
- packages/design_system/lib/src/components/stat_tile.dart, gradient_progress_bar.dart

## Tasks
- [ ] `HeatmapGrid({required List<HeatmapCell> weeks...})` taking plain values (date label, level 0-4, tooltip text) so design_system does not depend on domain: 12x12 cells, radius 3, 3 gap, 7 rows, month labels `label` `textLo`, five level colours per spec, horizontal scroll to the latest week, per-cell `Semantics`/tooltip.
- [ ] `TimeBars` (rows of label, brand-gradient bar on a `line` track, value text), empty state text.
- [ ] Widget tests and goldens (levels, a year, empty); gallery entries in the example app; exported from the package.

## Acceptance
- Goldens approved by viewing them against the spec.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Wiring data (712, 713).
