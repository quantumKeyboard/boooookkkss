---
id: 413
title: "Collections and tags in the UI"
phase: 4
type: feature
status: done
labels: [app, library]
milestone: M4
blocked_by: [403, 412]
features: [F-LIB-06]
modules: [library, data]
---

# 413 · Collections and tags in the UI

## Goal
Create collections, add/remove books, tag books, filter the library.

## Read first
- docs/modules/library.md 'Collections and tags'
- docs/modules/data.md

## Tasks
- [x] Tests first. Detail `…` menu: tags (create/attach/detach) and collections (create, add/remove); long-press menu on a grid cover with the same actions.
- [x] Filter chips under the Library top bar (one tag or one collection at a time) narrowing every section; the filter is part of the route query.
- [x] Collection management: rename, delete (tombstone) from the `…` menu of the Library.

## Acceptance
- Widget tests: create a collection, add two books, remove one, tag a book, filter by tag; deleted collections vanish.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Sync of tags and collections (Phase 8).
