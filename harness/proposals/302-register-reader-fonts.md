# Proposal (Phase 3 kickoff, applied by T302): register the bundled reader fonts with MuPDF

**Status:** APPLIED 2026-12-14 by T302 (approved by the owner in the Phase 3 chat). The `page_height_pt` comment had
already been corrected by proposal 110, so only the new function was added to the header.

## The problem
`toUserCss` (design_system, FINAL) writes `font-family: "Lora", serif`. MuPDF's HTML engine resolves a family through
`@font-face` rules, then its built-in fonts, then `fz_load_system_font` (`source/html/html-font.c`). libreader installs
no system-font loader, so every reader font falls back to MuPDF's built-in serif/sans. F-RDR-03 ("font family ...
changes the EPUB rendering") cannot pass.

## Change
1. `native/libreader/include/libreader.h` (FINAL), new function:
   ```c
   /* Make a font file available to reflowable layout under a CSS family name. Call after lr_init and before
      lr_layout uses it; safe to call again (same family/bold/italic replaces). Paths are UTF-8; the file is read
      at registration. Backed by fz_install_load_system_font_funcs. */
   LR_API lr_status lr_register_font(const char* utf8_family, const char* utf8_path, int32_t bold, int32_t italic);
   ```
   The same edit corrects the `page_height_pt` comment that still says "use a very large value for tall page
   continuous mode" (ADR 0009, Consequences): it becomes "the viewport height; continuous mode stacks pages".
2. `docs/modules/reader_ffi.md` (FINAL), `ReaderEngine` gains:
   ```dart
   Future<void> registerFont({required String family, required String path, bool bold = false, bool italic = false});
   ```
3. `docs/modules/libreader.md` gains a line on the font registry (process-wide, mutex-guarded, fonts held for the
   engine's lifetime).

## Notes
- The chapter-text reference layout uses publisher CSS only, so registered fonts never change chapter offsets.
- The app copies the bundled font assets to a cache directory once (Android assets are not files) and registers them.
