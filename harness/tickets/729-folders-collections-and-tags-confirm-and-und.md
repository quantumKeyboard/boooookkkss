---
id: 729
title: "Folders, collections and tags: confirm and undo"
phase: 7
type: feature
status: in-progress
labels: [polish, library]
milestone: M7b
blocked_by: [728]
features: [F-LIB-07]
modules: [library]
---

# 729 · Folders, collections and tags: confirm and undo

## Goal
Confirm for removing a watched folder (optional 'also remove its books'), confirm/undo for deleting a collection, tag management with delete.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D5
- docs/modules/library.md

## Tasks
- [ ] Widget tests for each.

## Acceptance
- No folder, collection or tag is removed without a confirm or Undo.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
