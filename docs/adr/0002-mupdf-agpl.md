# ADR 0002 — MuPDF engine, AGPL-3.0

**Status:** accepted · 2026-12-12

## Context
Need PDF + EPUB + MOBI + FB2 + XPS + CBZ with reflowable layout. Building our own EPUB layout engine would take months.

## Decision
Use MuPDF (pinned release, git submodule) and license the project AGPL-3.0.

## Consequences
- One engine covers almost every format; reflow via `fz_layout_document`; user CSS for fonts/themes.
- iOS App Store is out (AGPL conflict) — accepted; Android + Windows only.
- Format verification results for the pinned version are recorded below in Phase 1.

## Pinned version (T003, 2026-12-12)
- Submodule: `third_party/mupdf` → https://github.com/ArtifexSoftware/mupdf.git
- Tag **1.28.7** (latest stable release tag on 2026-12-12), commit `7f219ad862f17bb33eb1f4f716a8c03c1b588d9e`.
  Nested `thirdparty/*` submodules are pinned by that commit (`git submodule update --init --recursive`).
- Windows x64 build: `native/scripts/build_mupdf_windows.ps1` (official `platform/win32/mupdf.sln`, library projects only,
  toolset overridden to v143 from outside; MuPDF sources untouched). Output in git-ignored `native/prebuilt/windows-x64/`.
- Minimal fonts: the script defines `TOFU_CJK_EXT`, `TOFU_EMOJI`, `TOFU_HISTORIC` (MuPDF's documented switches), so those font
  sets are not referenced by `libmupdf.lib`. Basic CJK, Latin/Cyrillic/Greek and the Base-14 stay. `libresources.lib` (46 MB)
  still holds every font object, but the linker only pulls referenced objects into the final binary, so the switches shrink the
  app, not the `.lib`. Pass `-FullFonts` to build without the switches. Final binary size is to be measured when T102 links it.
- Linking note for T102: besides `libmupdf.lib` an app needs `libthirdparty`, `libresources`, `libharfbuzz`, `libextract`,
  `libleptonica`, `libtesseract`, `libzxing`, `libmubarcode`, `libpkcs7` (MuPDF's projects reference all of them).

- Android build (T004): `native/scripts/build_mupdf_android.sh` builds `arm64-v8a` and `x86_64` at **API 26** with
  **NDK 28.2.13676358** (newest installed; 27.1.12297006 is also present — the script takes `ANDROID_NDK_HOME` or the highest
  version under `$ANDROID_SDK_ROOT/ndk`). It drives MuPDF's own `Makefile` (`make libs`, cross-compiled with the NDK's clang and
  `llvm-ar`, NDK-bundled GNU make on Windows) instead of `platform/java/Android.mk`: that file hard-codes
  `-DTOFU_NOTO/-DTOFU_CJK/-DTOFU_SIL` and compiles only the URW fonts, so there would be no Noto fallback fonts. The script uses the
  same minimal-font switches as Windows (`TOFU_CJK_EXT`, `TOFU_EMOJI`, `TOFU_HISTORIC`) and `-fPIC`. Output (git-ignored):
  `native/prebuilt/android/<abi>/libmupdf.a` + `libmupdf-third.a` (~26 MB + ~14 MB each). Linking note for T107: harfbuzz is C++, so
  the final shared object needs the NDK C++ runtime (`c++_shared`/`c++_static`) plus `-lm -llog`.

## Format verification (fill in during Phase 1)
| Format | Opens | Text extract | Notes |
|---|---|---|---|
| PDF | | | |
| EPUB | | | |
| MOBI | | | |
| FB2 | | | |
| XPS | | | |
| CBZ | | | |
| TXT | | | |
