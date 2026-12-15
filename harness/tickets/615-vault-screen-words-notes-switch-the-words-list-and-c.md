---
id: 615
title: "Vault screen: Words | Notes switch, the Words list and card detail"
phase: 6
type: feature
status: todo
labels: [app, vault]
milestone: M6
blocked_by: [609]
features: [F-VOC-04]
modules: [dictionary, design_system]
---

# 615 · Vault screen: Words | Notes switch, the Words list and card detail

## Goal
The Vault shows saved words as cards, with search, a per-book filter, a detail sheet, Open in book and Remove.

## Read first
- docs/modules/dictionary.md 'app: Vault'
- docs/design/VISUAL_SPEC.md (Vault/tab screens, cards, section headers)
- app/lib/features/vault/vault_screen.dart
- app/lib/features/annotations/annotations_sheet.dart (chips, rows that jump)

## Tasks
- [ ] Replace the placeholder: adaptive screen (phone top bar / desktop title) with the **Words | Notes** switch (Notes is filled by 617; until then a placeholder section).
- [ ] Words: cards newest first from `VocabRepo.watchAll`; search over word, definition, sentence, book; book chips; empty state with the ornament divider; card = word, first sense, at most 4 synonyms, sentence with the word in bold, book title.
- [ ] Detail sheet: all saved senses, **Open in book** (opens the reader at the card's range: the quote is verified first and `reanchor` used when the text moved; a card whose book is not on this device says so), Remove.
- [ ] Widget tests per state; goldens for the list and the empty state on phone and desktop widths.

## Acceptance
- F-VOC-04 step 1 holds in widget tests: the vault shows cards.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Export (619); Notes (617).
