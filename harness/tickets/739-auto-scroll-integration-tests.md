---
id: 739
title: "Auto-scroll integration tests"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [738]
features: [F-RDR-09]
modules: [reader]
---

# 739 · Auto-scroll integration tests

## Goal
Windows and emulator integration test.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- docs/modules/reader.md

## Tasks
- [ ] Write and run on both.

## Acceptance
- Passes on both.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
