---
id: 724
title: "Delete highlights, notes and bookmarks with undo"
phase: 7
type: feature
status: in-progress
labels: [polish, annotations]
milestone: M7b
blocked_by: [723]
features: [F-ANN-05]
modules: [annotations]
---

# 724 · Delete highlights, notes and bookmarks with undo

## Goal
Undo on the toolbar delete; delete in the reader Notes sheet (swipe/trash); Vault notes delete; delete all highlights of a book (confirm); the exported file for an emptied book is verified.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D1
- docs/modules/annotations.md

## Tasks
- [ ] Widget tests: swipe, trash button, Undo, painted highlight vanishes at once and returns on Undo.
- [ ] Exporter test for the last-annotation-deleted case (`Books/<title>.md`).

## Acceptance
- Every annotation list can delete with Undo.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
