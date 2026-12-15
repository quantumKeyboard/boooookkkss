---
id: 609
title: "Save to Vault from the popup"
phase: 6
type: feature
status: done
labels: [app, dictionary, vault]
milestone: M6
blocked_by: [604, 605, 608]
features: [F-VOC-02, F-VOC-04]
modules: [dictionary, data]
---

# 609 · Save to Vault from the popup

## Goal
Save adds a vault card with the sentence, the book, the word's anchored range and the definition snapshot; a saved word shows Saved and can be removed.

## Read first
- docs/modules/dictionary.md 'app: lookup popup' (save)
- packages/data (VocabRepo, T605)

## Tasks
- [x] Save: reads the chapter text around the word (`chapterTextRange`, 600 units each side), `sentenceAround`, `rangeWithContext` for the word, the snapshot (first 3 senses, at most 8 synonyms each) and lemma from the entry (word lower-cased when not in WordNet); `VocabRepo.add`; the dedupe rule makes a second tap a no-op that shows Saved.
- [x] The popup shows Saved / Remove when the lemma has a card at this anchor; Remove tombstones it.
- [x] Widget tests with an in-memory repo and a fake book: the saved card has sentence, book, range, snapshot; saving twice makes one card; remove; no-entry words can be saved without a snapshot.

## Acceptance
- F-VOC-02 step 1 holds: Save adds a vault card with the sentence and the book.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The Vault screen (615).
