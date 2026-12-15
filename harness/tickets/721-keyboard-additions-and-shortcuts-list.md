---
id: 721
title: "Keyboard additions and shortcuts list"
phase: 7
type: feature
status: done
labels: [polish, reader]
milestone: M7a
blocked_by: [720]
features: []
modules: [reader, settings]
---

# 721 · Keyboard additions and shortcuts list

## Goal
Home/End, +/-, Ctrl+T in the reader and a shortcuts list in Settings > Reading.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A4
- docs/modules/reader.md

## Tasks
- [x] Key tests; the list is generated from the same const map as `_onKey` so they cannot drift.
- [x] Settings gets a Reading group with the list only.

## Acceptance
- Every listed shortcut works.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
