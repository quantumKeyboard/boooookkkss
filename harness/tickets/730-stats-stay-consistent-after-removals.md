---
id: 730
title: "Stats stay consistent after removals"
phase: 7
type: feature
status: in-progress
labels: [polish, stats]
milestone: M7b
blocked_by: [729]
features: [F-LIB-07]
modules: [stats, data]
---

# 730 · Stats stay consistent after removals

## Goal
Titles for removed books on Stats; 'Books finished' keeps counting removed finished books (percents from the progress table).

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D6
- docs/modules/stats.md
- docs/modules/data.md

## Tasks
- [ ] Provider tests; additive `ProgressRepo` percents stream documented in `docs/modules/data.md`.

## Acceptance
- Removing a book never rewrites history.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
