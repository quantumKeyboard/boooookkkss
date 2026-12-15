---
id: 732
title: "Milestone B: delete and undo"
phase: 7
type: milestone
status: done
labels: [polish, app]
milestone: M7b
blocked_by: [723, 724, 725, 726, 727, 728, 729, 730, 731]
features: [F-LIB-07, F-ANN-05]
modules: [app]
---

# 732 · Milestone B: delete and undo

## Goal
Close chunk B: gate, owner checks, flip features.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- prompts.md Closing a phase

## Tasks
- [x] Gate as in 722; owner checklist (remove a book, undo, rescan, delete a note/word/session).

## Acceptance
- Owner accepts chunk B.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Try removals and undo on both devices.
