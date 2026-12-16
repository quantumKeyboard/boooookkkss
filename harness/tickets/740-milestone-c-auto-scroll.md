---
id: 740
title: "Milestone C: auto-scroll"
phase: 7
type: milestone
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [733, 734, 735, 736, 737, 738, 739]
features: [F-RDR-09]
modules: [reader]
---

# 740 · Milestone C: auto-scroll

## Goal
Close chunk C.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- prompts.md Closing a phase
- docs/modules/reader.md

## Tasks
- [ ] Gate as in 722; owner checklist (read with auto-scroll, speed, pause by touch, screen stays on).

## Acceptance
- Owner accepts chunk C.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Read with it for a few minutes on the phone.
