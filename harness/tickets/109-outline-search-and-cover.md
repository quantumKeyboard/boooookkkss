---
id: 109
title: "Outline, search and cover"
phase: 1
type: feature
status: done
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
- [x] `lr_outline_get`/`lr_free_outline` mapping entries to (chapter, offset).
- [x] `lr_search`/`lr_free_hits` (case-insensitive, max hits).
- [x] Dart wrappers + tests using known phrases from fixtures/expected.json. `outline({required String bookId})`
  landed 2026-12-14 after the contract decision below (proposal option 1).
- [x] Cover: falls forward past blank leading pages (pride-and-prejudice page 0, noted in T106).

## Was blocked — resolved 2026-12-14 (option 1 applied to docs/modules/reader_ffi.md)
`BookDocument.outline()` returns `List<OutlineItem>`, and `OutlineItem.target` is an `Anchor` with a required
`bookId`. That id is `books.id`, a UUIDv7 the library assigns (DESIGN §11), and a `BookDocument` never knows it.
Shipping it would mean inventing an id. Proposal with options: `harness/proposals/109-outline-book-id.md`
(recommended: `outline({required String bookId})`). Once the spec is decided, finishing is about 15 minutes of work,
listed in the proposal's "To unblock" section. Then F-ENG-08 can pass: the other three acceptance steps are verified.

## Acceptance
- F-ENG-08 acceptance met; every libreader.h function now has a C test and a Dart test.

## Verify
```bash
bash scripts/verify.sh --native && bash scripts/verify.sh --changed
```
