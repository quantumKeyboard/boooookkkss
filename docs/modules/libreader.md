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
- Text: stext pages from the cached display list (`fz_new_stext_page_from_display_list`) with
  `FZ_STEXT_PRESERVE_IMAGES` (`FZ_STEXT_CLIP` off for reflowable docs); compute chapter-relative UTF-16 offsets.
  **Chapter text** (decided in T108, proposal 108) = the chapter's drawn characters minus whitespace and U+00AD,
  in flow order, joined by `' '`/`'\n'` separators taken from a reference layout (fixed docs: the page;
  reflowable: a second `fz_document` laid out at 100000×100000 pt with publisher CSS only). `lr_page_text_get`
  maps the current layout's characters onto it by index and fails with LR_E_INTERNAL if they do not match.
  Separator glyphs have an empty box. Plain concatenation of page text is NOT stable (MuPDF drops wrap spaces
  and unused soft hyphens).
  - User/theme CSS must not change *what* is drawn (no `display:none`, generated content, `text-transform`).
  - The reference document reopens the book by `doc->path`: the path must stay valid while the doc is open
    (Android/SAF: open from a stable app-private copy).
  - Chapter-text cache: 4 chapters (count-capped, like the 8-entry display-list cache): an explicit exception
    to "caches are MB-capped" until measured.

- **Reader fonts** (proposal 302): `lr_register_font` keeps font files (as `fz_buffer`s) in a process-wide registry
  behind its own mutex (always taken last), served through `fz_install_load_system_font_funcs`. MuPDF asks it only for
  families that are neither `@font-face` rules nor built-ins. A missing style uses the family's closest registered
  style with fake bold/italic. Released with the base context. Fonts are cached per document (HTML font set), so a
  family registered later reaches a document when it is reopened.

## Build
- `native/libreader/CMakeLists.txt` builds `libreader` (shared) linking MuPDF static libs.
- `native/scripts/build_mupdf_windows.ps1` (MSVC x64) and `native/scripts/build_mupdf_android.sh` (NDK; arm64-v8a, x86_64).
- `packages/reader_ffi` is a Flutter `plugin_ffi` package whose `windows/` and `android/` CMake include this.

## Tests
`native/libreader/tests/lr_tests.c` — executable run by `scripts/verify.sh --native`, iterating `fixtures/`.
