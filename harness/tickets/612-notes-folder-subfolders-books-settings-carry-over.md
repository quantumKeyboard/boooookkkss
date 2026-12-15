---
id: 612
title: "Notes folder: subfolders, Books/, settings carry over"
phase: 6
type: feature
status: done
labels: [app, annotations]
milestone: M6
blocked_by: []
features: [F-VOC-05, F-ANN-04]
modules: [annotations, data]
---

# 612 · Notes folder: subfolders, Books/, settings carry over

## Goal
The export folder becomes the notes folder: annotation exports go to `Books/`, and the old settings carry over.

## Read first
- docs/modules/dictionary.md 'The notes folder'
- docs/modules/annotations.md 'app' (Export)
- app/lib/features/annotations/export_target.dart
- app/lib/features/annotations/exporter.dart
- app/lib/features/annotations/auto_sync.dart

## Tasks
- [x] `SettingsKeys.notesFolder`, `notesAutoSync`, `notesLayoutVersion`; a one-time copy from the Phase 5 keys when the new ones are missing (never overwrites).
- [x] `ExportTarget` gains `subfolder(name)`, `list()`, `read(name)`, `delete(name)`; `DirectoryExportTarget` implements them (worker isolate; the atomic temp-and-rename write stays); a fake in-memory target for tests.
- [x] The Phase 5 exporter, auto-sync and sheet footer use the notes keys and write through `subfolder('Books')`; the footer text shows the folder. Existing Phase 5 tests are updated, not weakened.
- [x] Tests: settings fallback (old key only, both keys, neither); exports land in `Books/`; the temp file never remains; auto-sync still writes within 1-2 s of a change (the T513 test).

## Acceptance
- Annotation export and auto-sync work as before, inside `<folder>/Books/`.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Android SAF (613); migration (614); vocabulary files (619).
