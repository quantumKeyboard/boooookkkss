---
id: 107
title: "Android: build reader_ffi for arm64-v8a/x86_64 and run the tracer bullet"
phase: 1
type: feature
status: done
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
- [x] Wire the plugin's Android CMake to libreader + prebuilt MuPDF for both ABIs; minSdk 26.
- [x] Fixtures for Android tests: bundle the small fixtures as test assets copied to app storage at test start.
- [x] Run `engine_probe_test` on an x86_64 emulator.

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

## Needs owner
Owner: run the probe screen on the S25+ during M1 review (`cd app && flutter run -d <device-id>`, tap
"Engine probe (dev)", pick each fixture). F-ENG-05 stays `passes: false` until then: its second step is the S25+.

## Done (2026-12-14)
- App + plugin minSdk 26; `abiFilters` arm64-v8a, x86_64 (MuPDF is prebuilt only for those). The CMake Android
  branch in native/libreader worked unchanged; libreader.so needs only libc/libm/libdl/liblog.
- Fixtures: `app/assets/dev_fixtures/` (alice EPUB + text-outline PDF, byte-exact copies, unit-tested), extracted
  to `Directory.systemTemp/probe_fixtures` when the repo's fixtures/ is not reachable. Delete with `app/lib/dev/`.
- Placeholder home has a dev-only "Engine probe (dev)" button so a person can reach the probe.
- engine_probe_test green 4× on emulator-5554 (bk_pixel, API 36 x86_64) and on Windows.
