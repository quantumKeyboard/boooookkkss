---
id: 004
title: "Build MuPDF static libs for Android (arm64-v8a, x86_64)"
phase: 0
type: chore
status: in-progress
labels: [native, android]
milestone: M0
blocked_by: [003]
features: [F-SET-04]
modules: [libreader]
---

# 004 · Build MuPDF static libs for Android (arm64-v8a, x86_64)

## Goal
MuPDF static libraries for Android ABIs, reproducibly built by a script.

## Read first
- docs/modules/libreader.md
- native/libreader/CLAUDE.md

## Tasks
- [x] Write `native/scripts/build_mupdf_android.sh` using the NDK from the Android SDK (detect via `ANDROID_NDK_HOME` or `$ANDROID_SDK_ROOT/ndk/<latest>`), following MuPDF's documented Android build for the pinned version.
- [x] Outputs: `native/prebuilt/android/{arm64-v8a,x86_64}/libmupdf*.a`. Min API 26.
- [x] Document the NDK version used in ADR 0002's 'Pinned version' section.

## Acceptance
- Script produces static libs for both ABIs from a clean checkout.

## Verify
```bash
bash native/scripts/build_mupdf_android.sh
ls native/prebuilt/android/*
```

## Out of scope
- The Flutter plugin wiring (ticket 107)

## Needs owner (only if blocked)
If the NDK is not installed, give the exact SDK Manager package name.
