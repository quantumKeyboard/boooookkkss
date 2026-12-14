---
id: 307
title: "Page geometry: per-chapter page-offset table + cropped-heights test"
phase: 3
type: feature
status: in-progress
labels: [reader, perf]
milestone: M3
blocked_by: [306]
features: [F-RDR-01, F-RDR-05]
modules: [reader, reader_ffi, data]
---

# 307 · Page geometry: per-chapter page-offset table + cropped-heights test

## Goal
Build each chapter's `ChapterPages` from page text off the UI isolate and cache it by signature (ADR 0009).

## Read first
- docs/adr/0009-continuous-layout.md
- docs/modules/reader.md (PageGeometry)

## Tasks
- [ ] `PageGeometry` impl: chapter tables lazily, from `LayoutCacheRepo` or built via `pageText` per page; signature from ReaderPrefs + viewport (incl. height).
- [ ] `locate(anchor)` and `anchorAt(page, y)`; unit tests with a fake document.
- [ ] Integration test (Windows): P&P chapter 11 at the phone (400×700 pt, 12 pt) and desktop (700×900, 14 pt) layouts: the sum of cropped page heights equals the tall-page (1e5) content height (15,491.6 / 12,057.7 pt), within one line height; record the gap actually measured in PROGRESS.
- [ ] Handle the blank page 0 of pride-and-prejudice.epub (empty page = zero height).

## Acceptance
- Tables are built once per signature (second open reads the cache).
- Cropped-heights test passes and the measured join gaps are recorded.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter test integration_test/page_geometry_test.dart -d windows
```

## Out of scope
- Rendering (T308/T309).
