---
id: 302
title: "Register bundled reader fonts with MuPDF"
phase: 3
type: feature
status: in-progress
labels: [engine, reader]
milestone: M3
blocked_by: [301]
features: [F-RDR-03]
modules: [libreader, reader_ffi, design_system]
---

# 302 · Register bundled reader fonts with MuPDF

## Goal
Make the CSS-chosen reader font actually render (proposal 302).

## Read first
- harness/proposals/302-register-reader-fonts.md
- docs/modules/libreader.md
- docs/modules/reader_ffi.md
- third_party/mupdf/source/html/html-font.c (fz_load_html_font)

## Tasks
- [ ] Apply proposal 302 to libreader.h, libreader.md, reader_ffi.md (allowed edits: exactly those in the proposal) and mark it APPLIED.
- [ ] C: `lr_register_font` with a process-wide registry behind `fz_install_load_system_font_funcs`; C test: an EPUB laid out with `font-family: "Lora"` after registering Lora renders differently from before, and page text is unchanged.
- [ ] Regenerate ffigen bindings; `ReaderEngine.registerFont` (runs off the UI isolate); Dart test.
- [ ] A helper in the app (used by T306) that copies design_system's reader font assets to a cache dir once and registers each (regular/bold/italic where bundled).

## Acceptance
- Changing the reader font changes the rendered EPUB tile (test in C and Dart).
- Chapter text and offsets are unchanged by the font.

## Verify
```bash
bash scripts/verify.sh --native
bash scripts/verify.sh --changed
```

## Out of scope
- Font picker UI (T312).
