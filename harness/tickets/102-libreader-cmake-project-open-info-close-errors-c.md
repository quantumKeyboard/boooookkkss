---
id: 102
title: "libreader: CMake project, open/info/close, errors, C tests"
phase: 1
type: feature
status: in-progress
labels: [native, engine]
milestone: M1
blocked_by: [009]
features: [F-ENG-01]
modules: [libreader]
---

# 102 · libreader: CMake project, open/info/close, errors, C tests

## Goal
The first slice of libreader.h working on Windows with a C test executable.

## Read first
- native/libreader/include/libreader.h
- docs/modules/libreader.md
- native/libreader/CLAUDE.md
- fixtures/expected.json

## Tasks
- [x] `native/libreader/CMakeLists.txt` (shared lib `libreader`, option `LR_BUILD_TESTS`, links prebuilt MuPDF per platform).
- [x] Implement: `lr_last_error`, `lr_init` (base context + locks; workers can be stubbed until 103), `lr_shutdown`, `lr_doc_open/close`, `lr_doc_info_get`, `lr_free_doc_info`, `lr_layout`, `lr_page_size`, `lr_page_to_location`, `lr_location_to_page`.
- [x] `tests/lr_tests.c` + CTest: iterate fixtures/expected.json entries; assert format, has_text_layer; corrupt and password files return LR_E_OPEN / LR_E_PASSWORD with a message.
- [x] Fill the ADR 0002 format-verification table from test output (allowed edit).

## Acceptance
- `bash scripts/verify.sh --native` passes on Windows.
- No crash on corrupt input.

## Verify
```bash
bash scripts/verify.sh --native
```

## Out of scope
- Rendering (103)
- Dart bindings (104)
