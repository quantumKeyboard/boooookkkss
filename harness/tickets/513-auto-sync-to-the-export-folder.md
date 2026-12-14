---
id: 513
title: "Auto-sync to the export folder"
phase: 5
type: feature
status: todo
labels: [app, annotations]
milestone: M5
blocked_by: [512]
features: [F-ANN-04]
modules: [annotations]
---

# 513 · Auto-sync to the export folder

## Goal
With auto-sync on, a change to a book's annotations rewrites its file within 5 s.

## Read first
- docs/modules/annotations.md 'app'

## Tasks
- [ ] Service on `AnnotationsRepo.changes`, 1 s debounce per book, started with the app when `annotations.autoSync` is on.
- [ ] Test with fake time: highlight → file updated after the debounce, well under 5 s; several quick edits → one write; delete → file updated.

## Acceptance
- Tests pass; measured once in the integration test (515).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
