---
id: 742
title: "design_system: BarChart and SegmentedChips"
phase: 7
type: feature
status: done
labels: [polish, design_system]
milestone: M7d
blocked_by: [741]
features: [F-STA-04]
modules: [design_system]
---

# 742 · design_system: BarChart and SegmentedChips

## Goal
A bar chart (labels, tooltip, selection) and a tokens-only segmented toggle, with a gallery entry.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S1
- docs/modules/design_system.md

## Tasks
- [x] Component tests and goldens (phone, desktop, empty, long labels, text scale 1.3); view them.

## Acceptance
- No raw colours; goldens approved.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
