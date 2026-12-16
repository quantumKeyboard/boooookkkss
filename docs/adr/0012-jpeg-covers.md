# ADR 0012 — Cover thumbnails are JPEG files

**Status:** accepted · 2026-12-14 · Phase 4 kickoff; amends DESIGN §7.2 ("Covers stored as small WebP files") and §9.2
(`covers/<partialHash>.webp`)

## Context
DESIGN says covers are small WebP files. `BookDocument.cover()` returns raw RGBA pixels. Flutter's `dart:ui` can
encode only PNG; no maintained pure-Dart package encodes WebP; `flutter_image_compress` encodes WebP on Android only.
The indexer runs in background isolates, where `dart:ui` codecs are not available.

## Decision
Covers are **JPEG, quality 85, at most 400 × 600**, written by the pure-Dart `image` package in a background isolate to
`<coversDir>/<partialHash>.jpg`. `books.coverPath` stores the file name only. Covers are opaque (MuPDF renders over
white), so JPEG loses nothing a thumbnail needs, and it is smaller than PNG for page renders of photographs.
Flutter decodes it natively on both platforms.

## Consequences
- Covers are never shared between devices (no sync, ADR 0014): every device rebuilds its own `<partialHash>.jpg` cache from the book file.
- Switching to WebP later means rewriting the files; the extension in `coverPath` makes that detectable.
