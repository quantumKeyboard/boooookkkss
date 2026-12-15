---
id: 738
title: "Paged-mode auto-advance (optional)"
phase: 7
type: feature
status: deferred
labels: [polish, reader]
milestone: M7c
blocked_by: [737]
features: [F-RDR-09]
modules: [reader]
---

# 738 · Paged-mode auto-advance (optional)

## Goal
Timed page turns with the same pause rules. Defer if the owner has no use for it.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A3
- docs/modules/reader.md

## Deferred (T740, 2026-12-16)
The owner reads in scroll mode, the plan marks this optional and says to defer it. The paged view reports `canAutoScroll = false`, so the sheet action and Ctrl+Space do nothing there. Revisit if the owner asks.

## Tasks
- [ ] Tests with a fake timer.

## Acceptance
- Paged mode auto-advances at the chosen speed.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
