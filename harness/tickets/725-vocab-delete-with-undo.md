---
id: 725
title: "Vocab delete with undo"
phase: 7
type: feature
status: in-progress
labels: [polish, vault]
milestone: M7b
blocked_by: [724]
features: [F-ANN-05]
modules: [vault]
---

# 725 · Vocab delete with undo

## Goal
Swipe and detail-sheet Remove get Undo and the deferred commit.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D2

## Tasks
- [ ] Extend `app/test/features/vault` tests; confirm the existing exporter rule still deletes the word note when the last card goes.

## Acceptance
- Vocab removal is undoable.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
