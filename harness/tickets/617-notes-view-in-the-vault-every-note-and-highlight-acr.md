---
id: 617
title: "Notes view in the Vault: every note and highlight across books"
phase: 6
type: feature
status: in-progress
labels: [app, vault, annotations]
milestone: M6
blocked_by: [615]
features: [F-VOC-05]
modules: [annotations, data, library]
---

# 617 · Notes view in the Vault: every note and highlight across books

## Goal
The Vault's Notes section lists all highlights, notes and bookmarks of all books; a tap opens the reader there.

## Read first
- docs/modules/dictionary.md 'annotations additions', 'app: Vault'
- docs/modules/annotations.md 'AnnotationsRepo'
- app/lib/features/annotations/annotations_sheet.dart
- app/lib/features/library/library_providers.dart (libraryEntriesProvider)

## Tasks
- [ ] data: `AnnotationsRepo.watchAll()` (live annotations of all books, newest `updatedAt` first), in-memory tests incl. tombstones and ordering; the FINAL `annotations.md` already lists it.
- [ ] Notes section: grouped by book (title, newest group first), chips All, Highlights, Notes, Bookmarks, search (quote, note, title), rows = quote, note, colour dot, location label (no book is opened for the list: use the stored quote and the chapter number).
- [ ] Tap -> `readerStartProvider` opens the reader at the annotation's start (the T510 path); an annotation whose book is cloud-only says so.
- [ ] Widget tests: grouping, chips, search, tap-to-open, empty state; a test with 2,000 annotations builds the list lazily.

## Acceptance
- The Notes view shows every annotation across books and opens the reader at it (widget tests).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Scanning Markdown files in the folder (decided: app annotations only). Editing from the list.
