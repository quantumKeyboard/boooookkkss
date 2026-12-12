# ADR 0003 — Thin C shim (`libreader`) instead of direct MuPDF bindings

**Status:** accepted · 2026-12-12

## Decision
Write ~300–600 lines of C exposing a small, stable API (`native/libreader/include/libreader.h`).
Dart binds only this header via `ffigen`. MuPDF's `fz_try/fz_catch` (setjmp/longjmp) never crosses the FFI boundary.

## Consequences
- Tiny FFI surface, easy to test from C. Worker threads with cloned `fz_context` live in C.
- Async results posted with `Dart_PostCObject_DL` (Dart API DL) to a `ReceivePort`.
