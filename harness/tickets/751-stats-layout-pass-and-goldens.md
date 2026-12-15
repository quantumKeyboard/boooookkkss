---
id: 751
title: "Stats layout pass and goldens"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [750]
features: [F-STA-04]
modules: [stats]
---

# 751 · Stats layout pass and goldens

## Goal
Shared panel widget, two columns on desktop, refreshed phone/desktop/empty goldens.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan Area 3 layout
- docs/modules/stats.md

## Tasks
- [ ] Owner approves the goldens (batch of screenshots in chat).

## Acceptance
- Goldens approved.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Look at the goldens.
