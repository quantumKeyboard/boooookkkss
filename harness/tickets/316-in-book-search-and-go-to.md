---
id: 316
title: "In-book search and go-to"
phase: 3
type: feature
status: todo
labels: [reader]
milestone: M3
blocked_by: [310]
features: [F-RDR-04]
modules: [reader, reader_ffi]
---

# 316 · In-book search and go-to

## Goal
Search the book, jump to a hit and highlight it; go to a percentage/page.

## Read first
- docs/modules/reader_ffi.md (search)

## Tasks
- [ ] Search sheet: query → `search()` (off the UI isolate), results with context (`chapterTextRange`), tap → `goTo` + highlight the hit's glyph boxes in an overlay.
- [ ] Go-to: slider/percentage (and page number for fixed layout).

## Acceptance
- Tests: a hit jumps and its glyph boxes are painted; go-to 50 % lands mid-book.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
