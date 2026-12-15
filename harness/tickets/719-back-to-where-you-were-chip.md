---
id: 719
title: "Back-to-where-you-were chip"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7a
blocked_by: [718]
features: [F-RDR-08]
modules: [reader]
---

# 719 · Back-to-where-you-were chip

## Goal
A chip after a jump, plus Alt+Left, the mouse Back button (when a trail exists, else previous page) and a sheet entry.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A2, Q4
- docs/modules/reader.md

## Tasks
- [ ] Widget tests: chip appears after a TOC pick, tap returns to the old anchor, Alt+Left, auto-hide after about 8 s (fake clock), reduce-motion.
- [ ] Goldens `jump_back_chip` in Ink and Paper; view them against the reader spec.

## Acceptance
- Chip visible only after a jump and returns the reader to the old anchor.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
