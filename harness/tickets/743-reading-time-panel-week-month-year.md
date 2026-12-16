---
id: 743
title: "Reading time panel (Week / Month / Year)"
phase: 7
type: feature
status: done
labels: [polish, stats]
milestone: M7d
blocked_by: [742]
features: [F-STA-04]
modules: [stats]
---

# 743 · Reading time panel (Week / Month / Year)

## Goal
Panel with the toggle on the Stats screen.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S1
- docs/modules/stats.md

## Tasks
- [x] Screen test (toggle), goldens (phone, desktop, empty).

## Acceptance
- Toggle changes the bars.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
