---
id: 749
title: "Finished-books timeline"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [748]
features: [F-STA-04]
modules: [stats]
---

# 749 · Finished-books timeline

## Goal
Books finished per month and a cover strip.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S7
- docs/modules/stats.md

## Tasks
- [ ] Date-rule test (progress updatedAt), widget test.

## Acceptance
- Matches Books finished.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
