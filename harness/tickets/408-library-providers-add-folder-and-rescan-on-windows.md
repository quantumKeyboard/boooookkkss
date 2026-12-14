---
id: 408
title: "Library providers, Add folder and rescan on Windows"
phase: 4
type: feature
status: todo
labels: [app, library]
milestone: M4
blocked_by: [403, 406]
features: [F-LIB-01]
modules: [library, indexer]
---

# 408 · Library providers, Add folder and rescan on Windows

## Goal
The app side of watched roots on desktop: providers, FolderSource, background scan at start, watcher.

## Read first
- docs/modules/library.md
- app/lib/features/reader/reader_providers.dart
- app/lib/features/reader/book_opener.dart

## Tasks
- [ ] Providers (docs/modules/library.md Public API): roots, entries, shelves, filter, indexer, coverImage; the covers directory under app support.
- [ ] FolderSource: desktop implementation with file_selector's directory picker; a Library `+` menu with Add folder (VISUAL_SPEC §5.2); roots persisted; the indexer scans all roots at start in the background and watches them; a one-line progress indicator.
- [ ] BookOpener keeps one identity path: a picked file already in the library resolves to the same book (test), and a book indexed from a root opens by its book_files path.
- [ ] Widget tests with a fake FolderSource and indexer.

## Acceptance
- Adding a folder in a widget test shows its books; the app's startup does no IO on the UI isolate.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The grid UI (T410); Android (T409).
