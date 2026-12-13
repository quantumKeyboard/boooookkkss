---
id: 104
title: "reader_ffi plugin: bindings + open/info on Windows"
phase: 1
type: feature
status: in-progress
labels: [ffi, engine, windows]
milestone: M1
blocked_by: [101, 102]
features: []
modules: [reader_ffi]
---

# 104 · reader_ffi plugin: bindings + open/info on Windows

## Goal
A Flutter FFI plugin that builds libreader on Windows and exposes ReaderEngine.open + info.

## Read first
- docs/modules/reader_ffi.md
- native/libreader/include/libreader.h
- docs/modules/domain.md

## Tasks
- [x] `flutter create --template=plugin_ffi --platforms=windows,android packages/reader_ffi`; replace its sample C with a CMake include of `native/libreader`.
- [x] Add the package to the root pub workspace.
- [x] `ffigen.yaml` → `lib/src/bindings.g.dart` generated from libreader.h (commit generated file).
- [x] Initialise the Dart API DL (`NativeApi.initializeApiDLData`) in `ReaderEngine.start`.
- [x] Implement `ReaderEngine.start/open/dispose`, `BookDocument.info/layout/pageSize/pageToLocation/locationToPage/close` returning domain types; heavy calls via a helper isolate.
- [x] Dart tests (Windows host) over fixtures.

## Acceptance
- Tests open every fixture and match fixtures/expected.json.
- Debug assertion: FFI calls on the root isolate fail the test if they take > 1 ms.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Rendering (105)
- Android (107)
