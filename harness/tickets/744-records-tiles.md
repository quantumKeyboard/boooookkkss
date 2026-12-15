---
id: 744
title: "Records tiles"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [743]
features: [F-STA-04]
modules: [stats]
---

# 744 · Records tiles

## Goal
Total time, words read (about), pages, sessions, average and longest session, best day, words per minute.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S4
- docs/modules/stats.md

## Tasks
- [ ] Tests and refreshed goldens.

## Acceptance
- Numbers match the domain tests.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
