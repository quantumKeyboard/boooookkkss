---
id: 509
title: "Bookmarks"
phase: 5
type: feature
status: todo
labels: [app, reader, annotations]
milestone: M5
blocked_by: [504]
features: [F-ANN-03]
modules: [annotations, reader]
---

# 509 · Bookmarks

## Goal
Toggle a bookmark at the top of the screen; a bookmarked page shows a mark.

## Read first
- docs/modules/annotations.md 'app'

## Tasks
- [ ] Reader sheet action **Bookmark** / **Remove bookmark** and Ctrl+D; bookmark = point anchor at the position.
- [ ] Mark at the top-right of a page that holds a bookmark (theme text, dimmed).
- [ ] Widget tests: add → mark shown and row stored; toggle again → removed.

## Acceptance
- Widget tests pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
