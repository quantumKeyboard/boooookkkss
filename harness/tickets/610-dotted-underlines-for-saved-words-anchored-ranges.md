---
id: 610
title: "Dotted underlines for saved words (anchored ranges)"
phase: 6
type: feature
status: todo
labels: [app, reader, dictionary]
milestone: M6
blocked_by: [604, 605, 606]
features: [F-VOC-03]
modules: [dictionary, reader, design_system]
---

# 610 · Dotted underlines for saved words (anchored ranges)

## Goal
Every occurrence of a saved word, in any inflected form, in any book gets a dotted teal underline that follows the text through relayout.

## Read first
- docs/modules/dictionary.md 'app: dotted underlines'
- app/lib/features/annotations/annotated_page.dart (glyphBoxesIn, PaintedRange)
- packages/design_system/lib/src/reader_themes.dart (accent)

## Tasks
- [ ] `VocabUnderlines` model per page: `wordSpans` over the glyph text, set membership of the lower-case form against `watchSavedForms`, the rest lemmatised in one batch via `Dictionary.lemmas` (cached); result = anchored ranges `(chapter, start)-(chapter, end)` and their page rectangles from the glyph boxes.
- [ ] Painted in `AnnotatedPage` below highlights: dotted line, 1.5 dp, `ReaderTheme.accent` (the teal), no other teal anywhere in the reader; rebuilt when the saved set or the page text changes.
- [ ] Tap on an underlined word opens its popup (with Remove); the selection gestures still work on top of it.
- [ ] Tests: widget test with the fake `BookDocument` (saved 'run' underlines 'running' and 'ran'; nothing when the set is empty; works without the database for exact forms); a relayout test: the underlined glyphs spell the word at several font sizes, margins and themes on an EPUB, a PDF and the one-chapter book; the same word underlined in a second book.

## Acceptance
- F-VOC-03 holds in tests: saved words show a dotted teal underline in every book.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Performance measurement (611).
