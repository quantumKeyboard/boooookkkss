---
id: 728
title: "App: Remove from library"
phase: 7
type: feature
status: in-progress
labels: [polish, library]
milestone: M7b
blocked_by: [727]
features: [F-LIB-07]
modules: [library, detail]
---

# 728 · App: Remove from library

## Goal
Cover menu and detail `…` get Remove from library, with the confirm sheet (file stays; unchecked 'Also delete its highlights, notes and reading history'), Undo, and deletion of the Android picker copy off the UI isolate. Never delete the owner's own file.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D4
- docs/modules/library.md

## Tasks
- [ ] Widget tests: menu, confirm, undo, last book removed gives the empty library state, Home/Continue pill update; temp-dir test for the picker copy.

## Acceptance
- Removing and undoing a book works on both form factors.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Check on the phone that your file is still in Files after removing.
