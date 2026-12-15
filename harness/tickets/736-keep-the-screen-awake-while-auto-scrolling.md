---
id: 736
title: "Keep the screen awake while auto-scrolling"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [735]
features: [F-RDR-09]
modules: [reader]
---

# 736 · Keep the screen awake while auto-scrolling

## Goal
Vet `wakelock_plus` (owner approved the dependency) with the `dependency-vetting` skill, add it, call it on start/stop/pause/dispose/lifecycle behind a fake-able interface.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3, Q5
- docs/modules/reader.md

## Tasks
- [ ] Record the vetting in the PROGRESS entry.
- [ ] Unit tests of the calls; check on the emulator.

## Acceptance
- Screen stays on while running and is released on stop.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
