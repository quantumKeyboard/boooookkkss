---
id: 312
title: "Reader sheet: themes and typography, persisted per book"
phase: 3
type: feature
status: done
labels: [reader, design]
milestone: M3
blocked_by: [310, 311]
features: [F-RDR-03]
modules: [reader, design_system, data]
---

# 312 · Reader sheet: themes and typography, persisted per book

## Goal
Sun/moon toggle, theme row, font row, size slider, line spacing and margins; changes relayout and persist.

## Read first
- DESIGN §6.4, §6.5
- docs/modules/design_system.md (reader_themes)
- docs/design/VISUAL_SPEC.md

## Tasks
- [x] `ReaderSheet` per VISUAL_SPEC; mode switch (scroll/paged) lives here too.
- [x] `setPrefs`: user CSS via `toUserCss`, relayout when the signature changes, keep the anchor, persist to `reader.book.<id>` and `reader.defaults` (owner: last used becomes the default for unopened books).
- [x] Debounce slider-driven relayouts.

## Acceptance
- Font, size, line spacing, margins and theme visibly change the EPUB (integration check); prefs survive reopen; a new book gets the last used prefs.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter run -d windows
```

## Out of scope
- Paged view itself (T313).
