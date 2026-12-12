---
id: 111
title: "Android MuPDF build script: Windows path normalisation and safe failure path"
phase: 1
type: chore
status: todo
labels: [native, android, bug]
milestone: M1
blocked_by: []
features: []
modules: [libreader]
---

# 111 · Android MuPDF build script: Windows path normalisation and safe failure path

## Goal
`native/scripts/build_mupdf_android.sh` works from any Git Bash on this laptop and fails safely. These are M0 evaluator defects D1 and D2
(see `harness/reviews/M0.md`).

## Read first
- harness/reviews/M0.md (defects D1, D2)
- native/scripts/build_mupdf_android.sh
- docs/adr/0002-mupdf-agpl.md ("Pinned version")

## Tasks
- [ ] D1: normalise `ANDROID_NDK_HOME`, `ANDROID_SDK_ROOT` and `ANDROID_HOME` to forward-slash form (`cygpath -m` when available) before any
      path reaches make. Accept both `C:\…` and `C:/…` input.
- [ ] D2: define `restore_submodule` before `trap … EXIT`, so the script exits with the real failure code and always restores the submodule.
- [ ] D2: `--clean` builds into a temp directory and replaces `native/prebuilt/android/<abi>/` only after the build succeeds.

## Acceptance
- With `ANDROID_SDK_ROOT='C:\Users\shind\AppData\Local\Android\sdk'` (backslashes) and `ANDROID_NDK_HOME` unset,
  `bash native/scripts/build_mupdf_android.sh --clean x86_64` succeeds.
- `bash native/scripts/build_mupdf_android.sh bogusabi` exits 2 (not 127), and `git -C third_party/mupdf status --porcelain` is empty afterwards.
- A deliberately failing `--clean` build leaves the existing `native/prebuilt/android/<abi>/*.a` in place.

## Verify
```bash
ANDROID_SDK_ROOT='C:\Users\shind\AppData\Local\Android\sdk' bash native/scripts/build_mupdf_android.sh --clean x86_64
bash native/scripts/build_mupdf_android.sh bogusabi; echo "exit=$?"
git -C third_party/mupdf status --porcelain
```

## Out of scope
- minSdk 26 for the app (ticket 107 does it)
- Changing MuPDF sources or the pinned tag
