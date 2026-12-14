---
id: 409
title: "Android: SAF folder grant and the app-private mirror"
phase: 4
type: feature
status: done
labels: [app, android]
milestone: M4
blocked_by: [408]
features: [F-LIB-01]
modules: [library]
---

# 409 · Android: SAF folder grant and the app-private mirror

## Goal
Android watched roots: a persisted SAF tree grant, mirrored into app storage so books open from a stable path.

## Read first
- docs/modules/library.md 'Watched roots'
- app/android/app/src/main/

## Tasks
- [ ] Kotlin `SafMirror` + platform channel `boooookkkss/saf` in the app's MainActivity (no new dependency): pick tree (ACTION_OPEN_DOCUMENT_TREE with persistable read grant), list/copy supported files via DocumentsContract on a background thread (skip unchanged size+mtime, delete files that left the tree), release grant.
- [ ] Dart `AndroidFolderSource` (sync on start, resume and after Add folder; progress events); mirror path stored as the root's path; uses the same indexer as desktop.
- [ ] Dart tests against a fake channel; a Kotlin-free logic test for relative-path mapping.
- [x] (moved to T415: the `+` menu that starts the picker is built in T410) Check on the emulator (bk_pixel): push a few fixture books into a folder under /sdcard, add it with the system picker (drive the picker with adb input), see them indexed and open one. Record what was verified; anything not automatable goes to OWNER_TODO.

## Acceptance
- On the emulator a granted folder's books are copied to the mirror, indexed, and open from the mirror path; a second launch needs no new grant.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter build apk --debug
```

## Out of scope
- iOS; scoped storage outside SAF.

## Needs owner
- The S25+ check of the real picker flow (OWNER_TODO).
