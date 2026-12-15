---
id: 604
title: "Text helpers: sentenceAround and wordSpans"
phase: 6
type: feature
status: in-progress
labels: [dictionary]
milestone: M6
blocked_by: []
features: [F-VOC-02, F-VOC-03]
modules: [dictionary]
---

# 604 · Text helpers: sentenceAround and wordSpans

## Goal
Pure functions that find the sentence around a word and the words of a text, used by the save flow and the underlines.

## Read first
- docs/modules/dictionary.md 'Public API' (sentenceAround, wordSpans)
- docs/modules/libreader.md 'Text' (what chapter text looks like)

## Tasks
- [ ] `sentenceAround(chapterText, start, end)`: boundaries at . ! ? and an ellipsis followed by a space or closing quote, not after common abbreviations (Mr, Mrs, Dr, St, e.g., i.e., vs, etc.) or a single capital initial; white space collapsed; capped at 400 units around the word; never splits a surrogate pair; works when the word is at the start or end of the chapter.
- [ ] `wordSpans(text)`: runs of letters in any script (Unicode letter/mark), with ' and the curly apostrophe and - inside a word; offsets are UTF-16.
- [ ] Tests: examples from Pride and Prejudice's first chapter; abbreviations; quotes; very long sentences; CJK, Thai and emoji text does not crash and spans are within bounds; property tests: spans never overlap, are in order and cover only letters; the sentence always contains the word.

## Acceptance
- Tests pass, including the property tests.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Using them in the app (609, 610).
