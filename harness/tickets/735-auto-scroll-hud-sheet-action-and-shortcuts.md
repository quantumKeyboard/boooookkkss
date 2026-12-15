---
id: 735
title: "Auto-scroll HUD, sheet action and shortcuts"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7c
blocked_by: [734]
features: [F-RDR-09]
modules: [reader]
---

# 735 · Auto-scroll HUD, sheet action and shortcuts

## Goal
HUD pill (- speed + stop), reader-sheet action, Ctrl+Space, Up/Down for speed, Esc stops, speed persisted under `reader.autoScroll`.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3
- docs/modules/reader.md

## Tasks
- [ ] Widget tests; HUD goldens in Ink and Paper (no teal, no gradient).

## Acceptance
- Start, speed and stop work by touch and keys.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
