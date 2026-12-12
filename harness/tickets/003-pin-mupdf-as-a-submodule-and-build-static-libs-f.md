---
id: 003
title: "Pin MuPDF as a submodule and build static libs for Windows x64"
phase: 0
type: chore
status: done
labels: [native, windows]
milestone: M0
blocked_by: [001]
features: [F-SET-04]
modules: [libreader]
---

# 003 · Pin MuPDF as a submodule and build static libs for Windows x64

## Goal
MuPDF static libraries for MSVC x64, reproducibly built by a script.

## Read first
- docs/modules/libreader.md
- docs/adr/0002-mupdf-agpl.md
- native/libreader/CLAUDE.md

## Tasks
- [x] Add `third_party/mupdf` as a git submodule at the latest stable release tag (with its own submodules: `git submodule update --init --recursive`). Record tag + commit in ADR 0002 (append a 'Pinned version' section — this is the one allowed ADR edit).
- [x] Write `native/scripts/build_mupdf_windows.ps1`: builds MuPDF (libmupdf + libmupdf-third) for x64 Release and Debug using MuPDF's official Windows build path for that version (Visual Studio solution under `platform/win32` or its documented alternative). Output to `native/prebuilt/windows-x64/{Release,Debug}/`.
- [x] Keep fonts minimal if MuPDF offers a no-CJK/no-extra-fonts option (document size impact).
- [x] Git-ignore `native/prebuilt/`; the script is the source of truth.

## Acceptance
- Script runs from a clean checkout and produces the .lib files.
- ADR 0002 records the pinned tag.

## Verify
```bash
powershell -ExecutionPolicy Bypass -File native/scripts/build_mupdf_windows.ps1
ls native/prebuilt/windows-x64/Release
```

## Out of scope
- Modifying MuPDF sources
- Android (ticket 004)

## Needs owner (only if blocked)
If the Visual Studio C++ workload is missing, list the exact component names needed.
