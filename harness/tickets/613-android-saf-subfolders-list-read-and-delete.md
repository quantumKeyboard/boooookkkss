---
id: 613
title: "Android SAF: subfolders, list, read and delete"
phase: 6
type: feature
status: done
labels: [android, annotations]
milestone: M6
blocked_by: [612]
features: [F-VOC-05]
modules: [annotations]
---

# 613 · Android SAF: subfolders, list, read and delete

## Goal
On Android the notes folder (a SAF tree) supports `Books/` and `Vocabulary/`, listing, reading and deleting files.

## Read first
- docs/modules/dictionary.md 'The notes folder'
- app/android/app/src/main/kotlin/dev/quantumkeyboard/boooookkkss/SafExport.kt
- app/lib/features/annotations/export_target.dart (SafExportFolder)

## Tasks
- [x] `SafExport`: `mkdir(tree, parent, name)` (find or create), `list`, `read`, `delete`, all on the plugin's own thread, errors as typed channel errors; `write` unchanged (truncate and rewrite).
- [x] Dart `SafExportTarget.subfolder/list/read/delete` over the channel; unit tests with a fake channel.
- [x] Emulator integration test: pick a tree, write `Books/a.md` and `Vocabulary/b.md`, list, read back, delete.

## Acceptance
- The emulator test passes: subfolders created and files listed, read and deleted through SAF.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter test integration_test -d emulator-5554
```

## Out of scope
- Migration logic (614).
