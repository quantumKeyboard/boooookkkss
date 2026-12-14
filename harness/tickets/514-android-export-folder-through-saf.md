---
id: 514
title: "Android: export folder through SAF"
phase: 5
type: feature
status: done
labels: [app, android, annotations]
milestone: M5
blocked_by: [512]
features: [F-ANN-04]
modules: [annotations, library]
---

# 514 · Android: export folder through SAF

## Goal
On Android the export folder is a SAF tree (e.g. an Obsidian vault in Documents); files are written through the platform channel.

## Read first
- app/android/.../SafMirror.kt
- app/lib/features/library/android_folder_source.dart

## Tasks
- [x] Channel method to write (create or replace) `name.md` in a granted tree; persisted grant.
- [x] Check on the emulator by hand (adb) that the file appears and is replaced.

## Acceptance
- Emulator check recorded in PROGRESS.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
