---
id: 726
title: "Delete reading sessions"
phase: 7
type: feature
status: in-progress
labels: [polish, stats]
milestone: M7b
blocked_by: [725]
features: [F-ANN-05]
modules: [stats]
---

# 726 · Delete reading sessions

## Goal
Delete one session (Undo), delete all for a book (confirm sheet with count and time), via `save(copyWith(deleted: true))`.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D3
- docs/modules/stats.md

## Tasks
- [ ] Repo test: a tombstone survives a later smaller save (merge rule).
- [ ] Sessions sheet widget tests; `stats_providers_test` shows the numbers recompute; the session the recorder owns is not deletable.
- [ ] Additive line in `docs/modules/stats.md`: sessions can now be deleted by the owner (tombstone wins).

## Acceptance
- Deleting a session lowers the stats and cannot be undone after the window.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
