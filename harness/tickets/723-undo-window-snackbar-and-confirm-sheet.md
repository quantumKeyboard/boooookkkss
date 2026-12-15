---
id: 723
title: "Undo window, snackbar and confirm sheet"
phase: 7
type: feature
status: in-progress
labels: [polish, app]
milestone: M7b
blocked_by: [722]
features: [F-ANN-05]
modules: [app]
---

# 723 · Undo window, snackbar and confirm sheet

## Goal
App-level infrastructure: `PendingDeletes` (deferred commit, 5 s), undo snackbar, `ConfirmSheet` (phone sheet, desktop centred card), built from design_system tokens, no contract change.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D0 and principles

## Tasks
- [ ] Unit tests: timer commits once, Undo cancels, commit on dispose/pause, independent timers per id.
- [ ] Widget tests and goldens for the confirm sheet (phone, desktop) and snackbar placement above the tab bar.

## Acceptance
- A deleted item vanishes at once, returns on Undo and is written only after the window.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
