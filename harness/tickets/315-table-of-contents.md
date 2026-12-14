---
id: 315
title: "Table of contents"
phase: 3
type: feature
status: todo
labels: [reader]
milestone: M3
blocked_by: [310]
features: [F-RDR-04]
modules: [reader, reader_ffi]
---

# 315 · Table of contents

## Goal
TOC sheet that jumps to a chapter.

## Read first
- docs/modules/reader_ffi.md (outline)

## Tasks
- [ ] TOC sheet (levels indented, current chapter marked), `outline(bookId:)` off the UI isolate, loaded once per open.
- [ ] Tap → `goTo(target)`.
- [ ] Measure the outline time for P&P; if > 300 ms in Release, group entries by (chapter, page) in libreader (contract proposal first if the header changes).

## Acceptance
- Test: tapping an entry puts its anchor at the top.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
