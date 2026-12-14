---
id: 504
title: "Reader: highlights painted from annotations"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [502]
features: [F-ANN-01, F-ANN-02]
modules: [annotations, reader, design_system]
---

# 504 · Reader: highlights painted from annotations

## Goal
Pages show the book's highlights and notes in their colours, in scroll and paged mode, reflowable and fixed layout.

## Read first
- docs/modules/annotations.md
- docs/modules/reader.md
- app/lib/features/reader/hit_highlight.dart

## Tasks
- [x] design_system: `ReaderHighlights` (five muted fills per light/dark reader theme; no teal).
- [x] A per-layout page-text cache shared by hit highlights, annotation painting and (505) selection.
- [x] `chapterAnnotationsProvider` (watchChapter) and a painter: glyphs inside a range are filled; a note gets a small marker after its last glyph.
- [x] Widget tests with the fake document: a stored highlight is painted on its page in both modes; a deleted one disappears.

## Acceptance
- Widget tests pass; highlights painted under a dark and a light theme.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Creating highlights (505/506).
