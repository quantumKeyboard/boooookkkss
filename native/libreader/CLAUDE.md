# native/libreader — scoped rules

- C11. The contract is `include/libreader.h` (FINAL). Implementation in `src/`. Tests in `tests/`.
- Every MuPDF call inside `fz_try/fz_catch`. Nothing longjmps across the API boundary.
- One `fz_context` clone per worker thread; per-document mutex; share `fz_display_list`s across workers (read-only).
- Every allocation returned to Dart has a matching `lr_free_*`. Check with the C tests under AddressSanitizer
  on the Android/Linux-style build when possible; on MSVC use `/fsanitize=address` in the test build.
- MuPDF lives in `third_party/mupdf` (submodule, pinned tag). Do not modify MuPDF sources.
- Build scripts: `native/scripts/`. Windows uses MSVC x64; Android uses the NDK (arm64-v8a, x86_64).
- Run: `bash scripts/verify.sh --native`.
