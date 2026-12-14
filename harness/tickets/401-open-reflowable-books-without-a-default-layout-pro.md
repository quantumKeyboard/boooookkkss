---
id: 401
title: "Open reflowable books without a default layout (proposal 317)"
phase: 4
type: feature
status: done
labels: [native, engine]
milestone: M4
blocked_by: []
features: []
modules: [libreader, reader_ffi]
---

# 401 · Open reflowable books without a default layout (proposal 317)

## Goal
lr_doc_open stops laying a reflowable book out at MuPDF's default size; the cover render lays out on demand. Saves ~150 ms per open and brings the cached open under 400 ms. The indexer's cover pass depends on the on-demand layout.

## Read first
- harness/proposals/317-open-without-default-layout.md
- native/libreader/src/lr_doc.c
- native/libreader/src/lr_render.c
- docs/modules/libreader.md
- docs/modules/reader_ffi.md

## Tasks
- [x] C test first: `open_does_not_layout_reflowable` (page_count 0 and `lr_location_to_page` → LR_E_RANGE until `lr_layout`); `render_cover_lays_out_on_demand` for an EPUB opened and not laid out.
- [x] lr_doc_open skips load_page_table for reflowable documents; lr_render_cover (and any other call that needs pages and is meant to work straight after open) lays out at the default size when page_count is 0.
- [x] Edit the comment on `lr_doc_info.page_count` in libreader.h (allowed FINAL edit: comment only) and the `DocInfo.pageCount` / `cover` notes in docs/modules/reader_ffi.md; mark the proposal APPLIED.
- [x] Fix the existing C/Dart tests that read page_count straight after open; reader_ffi cover test on an EPUB without layout.
- [x] Measure P&P cached open on Windows (profile or the existing integration timing) and record the numbers in PROGRESS.

## Acceptance
- `bash scripts/verify.sh --native` green; reader_ffi tests green; cover of every fixture still works without a prior layout.
- Only the libreader.h comment changed in the FINAL header; no signature changed.

## Verify
```bash
bash scripts/verify.sh --native
bash scripts/verify.sh --changed
```

## Out of scope
- Any other libreader.h change. Cover-from-OPF extraction.
