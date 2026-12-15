---
id: 618
title: "Vocabulary Markdown: one note per word"
phase: 6
type: feature
status: in-progress
labels: [dictionary]
milestone: M6
blocked_by: [605]
features: [F-VOC-04]
modules: [dictionary]
---

# 618 · Vocabulary Markdown: one note per word

## Goal
A pure function renders a word's note, linking `[[Book Title]]`.

## Read first
- docs/modules/dictionary.md 'Public API' (renderVocabNote, exportWordFileName)
- packages/annotations/lib/src/markdown.dart (frontmatter style, file-name safety)

## Tasks
- [ ] `renderVocabNote`, `exportWordFileName`, `VocabExportCard`: frontmatter (word, saved, books as wiki links, tags: vocabulary, exported), the senses saved with the first card (pos, gloss, synonyms), then one block per card: `> sentence` with the word in **bold**, `- [[<book note name>]]`, location. The bold word is placed from the card's offsets when the sentence still contains it, else by search.
- [ ] File names: lemma lower-case, unsafe characters replaced like `exportFileName`; reserved Windows names handled.
- [ ] Snapshot tests (one card; three cards from two books; a word not in WordNet; a quote with `*`, `[`, `#` in it; CJK; empty sentence); property test: the output has valid frontmatter and never an unescaped `---` line inside a quote.

## Acceptance
- Snapshot and property tests pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Writing files (619).
