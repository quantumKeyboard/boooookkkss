---
id: 314
title: "Fixed layout: dark themes keep images; fit width / fit page / zoom"
phase: 3
type: feature
status: done
labels: [reader]
milestone: M3
blocked_by: [312]
features: [F-RDR-06]
modules: [reader, reader_ffi]
---

# 314 · Fixed layout: dark themes keep images; fit width / fit page / zoom

## Goal
PDFs in dark reader themes invert text but not images; fit and zoom for fixed layout.

## Read first
- DESIGN §4.1
- docs/modules/libreader.md (invert_text)

## Tasks
- [x] Dark theme → `TileRequest.invertText` + theme background; tile cache keys include it.
- [x] Integration test on a PDF fixture with an image: pixels inside an image block keep their colours, text pixels invert.
- [x] Fit width / fit page in the sheet for fixed layout; pinch and Ctrl+wheel zoom (tiles re-requested at the new scale).

## Acceptance
- F-RDR-06's acceptance verified by the integration test.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter test integration_test -d windows
```

## Out of scope
- Anything not in Tasks.
