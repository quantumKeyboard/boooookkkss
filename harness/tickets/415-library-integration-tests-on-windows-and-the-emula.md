---
id: 415
title: "Library integration tests on Windows and the emulator"
phase: 4
type: feature
status: in-progress
labels: [app, tests]
milestone: M4
blocked_by: [409, 411, 412, 413, 414]
features: [F-LIB-01, F-LIB-02, F-LIB-03, F-LIB-04, F-LIB-05, F-LIB-06]
modules: [library, indexer]
---

# 415 · Library integration tests on Windows and the emulator

## Goal
End-to-end proof on both platforms with a generated library.

## Read first
- app/integration_test/support/
- docs/modules/library.md

## Tasks
- [ ] integration_test: generate a library (nested folders, ~30 books from the fixtures), add it as a root, wait for the scan, see shelves and covers, open a detail, tap Continue, reach the reader; hold-pull a cover on Windows (mouse hover) and the emulator (long press); move a file and see the same book and progress.
- [ ] Run on Windows and on emulator-5554; record timings (scan of 30 books, library first paint) in PROGRESS.
- [ ] Flip F-LIB-0x `passes` only where every acceptance step is now verified.

- [ ] SAF on the emulator (moved from T409): push a few fixture books into a folder under /sdcard, add it with the system picker (drive it with adb input / uiautomator), see them mirrored, indexed and open one from the mirror path; relaunch needs no new grant.

## Acceptance
- Both integration runs green.

## Verify
```bash
cd app && flutter test integration_test -d windows
cd app && flutter test integration_test -d emulator-5554
```

## Out of scope
- Performance tuning beyond the DESIGN §12 budgets.
