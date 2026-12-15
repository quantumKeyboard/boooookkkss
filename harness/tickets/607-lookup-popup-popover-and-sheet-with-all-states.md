---
id: 607
title: "Lookup popup: popover and sheet with all states"
phase: 6
type: feature
status: in-progress
labels: [app, dictionary, reader]
milestone: M6
blocked_by: [606]
features: [F-VOC-02]
modules: [dictionary, reader, design_system]
---

# 607 · Lookup popup: popover and sheet with all states

## Goal
A themed popup shows an entry (and its not-installed, downloading, failed and no-entry states) as a desktop popover or a touch sheet.

## Read first
- docs/modules/dictionary.md 'app: lookup popup'
- docs/design/VISUAL_SPEC.md (reader sheet; no teal, no gradients in the reader)
- app/lib/features/annotations/note_sheet.dart (how a reader sheet is built)

## Tasks
- [ ] `LookupPopup` widget fed by a `LookupController` (word -> state: loading, entry, no entry, notInstalled, downloading(progress), failed(reason)); desktop = popover anchored near the word's rectangle, touch = reader sheet; reader-theme `surface`, display serif for the lemma.
- [ ] Content: lemma, the queried form when different, senses grouped by part of speech (3 shown, More), glosses, example, synonyms as chips (tap = look that up in place, with a Back chip), antonyms; Escape or tap outside closes; reduce-motion respected.
- [ ] Not installed: Download button, progress, Retry, checksum error named; lookups resume when ready.
- [ ] Widget tests per state with a fake `Dictionary` and a fake store; goldens for the entry state in two reader themes (approved against VISUAL_SPEC).

## Acceptance
- Widget tests and goldens pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Triggers (608); Save (609).
