---
id: 109
title: "Outline, search and cover"
phase: 1
type: feature
status: todo
labels: [engine]
milestone: M1
blocked_by: [108]
features: [F-ENG-08]
modules: [libreader, reader_ffi]
---

# 109 · Outline, search and cover

## Goal
Remaining libreader.h functions.

## Read first
- native/libreader/include/libreader.h
- docs/modules/reader_ffi.md

## Tasks
- [ ] `lr_outline_get`/`lr_free_outline` mapping entries to (chapter, offset).
- [ ] `lr_search`/`lr_free_hits` (case-insensitive, max hits).
- [ ] Dart wrappers + tests using known phrases from fixtures/expected.json.

## Acceptance
- F-ENG-08 acceptance met; every libreader.h function now has a C test and a Dart test.

## Verify
```bash
bash scripts/verify.sh --native && bash scripts/verify.sh --changed
```
