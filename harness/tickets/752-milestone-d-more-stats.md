---
id: 752
title: "Milestone D: more stats"
phase: 7
type: milestone
status: todo
labels: [polish, stats]
milestone: M7d
blocked_by: [741, 742, 743, 744, 745, 746, 747, 748, 749, 750, 751]
features: [F-STA-04, F-STA-05]
modules: [stats]
---

# 752 · Milestone D: more stats

## Goal
Close chunk D: gate, integration test on the new panels (Windows + emulator), owner checks, flip features.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- prompts.md Closing a phase
- docs/modules/stats.md

## Tasks
- [ ] Gate as in 722; add `integration_test/stats_panels_test.dart`.

## Acceptance
- Owner accepts chunk D.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Look at Stats on both devices.
