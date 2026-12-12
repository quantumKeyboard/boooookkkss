# Module: libreader (native C shim)

**Status:** FINAL · **Path:** `native/libreader/` · **Depends on:** MuPDF (`third_party/mupdf`, pinned tag)

## Responsibility
The only code that touches MuPDF. Exposes `include/libreader.h` (the contract). Owns worker threads,
per-thread cloned `fz_context`, the render queue, cancellation, and posting results to Dart.

## Internal design
- `lr_init` creates the base context with `fz_locks_context` (mutex array) and a store limit; spawns N workers
  (default: `min(4, cores-1)`), each with `fz_clone_context`.
- Documents: an `lr_doc` holds `fz_document*` plus a mutex. MuPDF document objects are not safe to use from
  two threads at once — **serialise per document**; parallelism comes from multiple documents/tiles queued
  with display lists: build `fz_display_list` per page once (cached, LRU), then rasterise tiles from the list
  on any worker (display lists are read-only and shareable).
- Every MuPDF call wrapped in `fz_try/fz_catch`; convert to `lr_status` + thread-local message.
- Cancellation: request ids in a set; workers check before and after rasterising.
- Async results: `Dart_PostCObject_DL` with a `Dart_CObject` array (see header).
- `invert_text`: render normally, then invert pixels outside `image_blocks` rectangles.
- Text: `fz_new_stext_page_from_page` with `FZ_STEXT_PRESERVE_IMAGES`; compute chapter-relative UTF-16 offsets.
  For reflowable docs, chapter text = concatenation of its pages' text in layout order (stable across layouts
  because it comes from the same HTML flow). **Verify this stability in ticket 108.**

## Build
- `native/libreader/CMakeLists.txt` builds `libreader` (shared) linking MuPDF static libs.
- `native/scripts/build_mupdf_windows.ps1` (MSVC x64) and `native/scripts/build_mupdf_android.sh` (NDK; arm64-v8a, x86_64).
- `packages/reader_ffi` is a Flutter `plugin_ffi` package whose `windows/` and `android/` CMake include this.

## Tests
`native/libreader/tests/lr_tests.c` — executable run by `scripts/verify.sh --native`, iterating `fixtures/`.
