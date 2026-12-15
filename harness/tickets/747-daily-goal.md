---
id: 747
title: "Daily goal"
phase: 7
type: feature
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [746]
features: [F-STA-04]
modules: [stats, settings]
---

# 747 · Daily goal

## Goal
Goal minutes setting (`stats.dailyGoalMinutes`, default 20), today progress, goal days marker. The streak stays at 5 min.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan S5
- docs/modules/stats.md

## Tasks
- [ ] Settings widget test, screen test.

## Acceptance
- Goal changes today's bar.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
