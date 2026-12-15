---
id: 731
title: "Integration tests for delete and undo"
phase: 7
type: feature
status: in-progress
labels: [polish, app]
milestone: M7b
blocked_by: [730]
features: [F-LIB-07, F-ANN-05]
modules: [app]
---

# 731 · Integration tests for delete and undo

## Goal
Windows and emulator: remove a book and undo; remove and rescan; delete a highlight and a session.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D4

## Tasks
- [ ] Write `integration_test/delete_test.dart`; run on both targets.

## Acceptance
- Passes on Windows and the emulator.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
