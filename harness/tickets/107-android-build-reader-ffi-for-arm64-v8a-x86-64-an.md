---
id: 107
title: "Android: build reader_ffi for arm64-v8a/x86_64 and run the tracer bullet"
phase: 1
type: feature
status: todo
labels: [android, native]
milestone: M1
blocked_by: [004, 106, 111]
features: [F-ENG-05]
modules: [reader_ffi, libreader]
---

# 107 · Android: build reader_ffi for arm64-v8a/x86_64 and run the tracer bullet

## Goal
Same tracer bullet on the Android emulator (and the owner's S25+ at the milestone).

## Read first
- docs/modules/libreader.md
- packages/reader_ffi/android/

## Tasks
- [ ] Wire the plugin's Android CMake to libreader + prebuilt MuPDF for both ABIs; minSdk 26.
- [ ] Fixtures for Android tests: bundle the small fixtures as test assets copied to app storage at test start.
- [ ] Run `engine_probe_test` on an x86_64 emulator.

## Acceptance
- Integration test passes on the emulator.
- APK builds for arm64-v8a.

## Verify
```bash
cd app && flutter build apk --debug
cd app && flutter test integration_test/engine_probe_test.dart -d emulator-5554
```

## Out of scope
- Performance tuning

## Needs owner (only if blocked)
Owner: run the probe screen on the S25+ during M1 review.
