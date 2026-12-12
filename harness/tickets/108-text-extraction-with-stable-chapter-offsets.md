---
id: 108
title: "Text extraction with stable chapter offsets"
phase: 1
type: feature
status: todo
labels: [engine, anchors]
milestone: M1
blocked_by: [104]
features: [F-ENG-06]
modules: [libreader, reader_ffi, domain]
---

# 108 · Text extraction with stable chapter offsets

## Goal
pageText + chapterTextRange/Length, with offsets that don't change when the layout changes (foundation for ADR 0004).

## Read first
- docs/DESIGN.md §8
- docs/modules/libreader.md (Text)
- docs/adr/0004-text-anchors.md

## Tasks
- [ ] Implement `lr_page_text_get`, `lr_free_page_text`, `lr_chapter_length`, `lr_chapter_text_range`, `lr_free_string` (+ image blocks).
- [ ] Dart: `pageText`, `chapterLength`, `chapterTextRange`.
- [ ] Stability test: for the long EPUB fixture, build chapter text from pages at 12 pt and at 22 pt; assert identical strings and identical offsets for 100 sampled glyphs.

## Acceptance
- F-ENG-06 acceptance met.

## Verify
```bash
bash scripts/verify.sh --native && bash scripts/verify.sh --changed
```

## Out of scope
- Selection UI
