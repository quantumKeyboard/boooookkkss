# ADR 0011 — TXT books are not supported

**Status:** accepted · 2026-12-14 · owner decision at the Phase 3 kickoff; closes ADR 0009's TXT follow-up

## Context
MuPDF turns a `.txt` file into a single `<pre>` block. Chapter text is defined by a reference layout on a
100000 pt page (libreader, proposal 108), and on that block `lr_chapter_length` takes 8.6–12.7 s (ADR 0009, item 6:
a quadratic MuPDF path). Fixing it means changing the reference layout, which changes every chapter offset, so it had
to happen before Phase 3 persists anchors or never. DESIGN §3 listed TXT as "to verify; not promised".

## Decision
Drop TXT. The reference layout stays as it is.
- The reader refuses a book whose `DocInfo.format` is `BookFormat.txt` with a "format not supported" message; the
  library (Phase 4) does not index `.txt` files.
- `BookFormat.txt` stays in the FINAL domain enum, so the engine can still report what it opened.

## Consequences
Chapter offsets are final for every supported format from Phase 3 on. Reopening TXT later needs a new ADR and a
reference-layout change that keeps existing offsets (for example, a separate path only for TXT).
