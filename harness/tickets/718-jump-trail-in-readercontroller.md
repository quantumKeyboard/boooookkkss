---
id: 718
title: "Jump trail in ReaderController"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7a
blocked_by: [717]
features: [F-RDR-08]
modules: [reader]
---

# 718 · Jump trail in ReaderController

## Goal
Remember where a jump came from: `goBack()`, `canGoBack`, `trailDepth`.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A2
- docs/modules/reader.md

## Tasks
- [ ] Unit tests: push threshold (more than about one screen or a chapter change), pop order, TOC/search/go-to/notes/Vault jumps push, a bookmark on the same screen does not.
- [ ] Implement in `reader_controller.dart`; additive docs line in `docs/modules/reader.md` (owner approved the additive change).

## Acceptance
- Controller tests pass; no existing contract member changed.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
