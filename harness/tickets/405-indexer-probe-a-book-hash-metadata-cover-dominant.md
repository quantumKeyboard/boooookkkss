---
id: 405
title: "Indexer: probe a book (hash, metadata, cover, dominant colour)"
phase: 4
type: feature
status: todo
labels: [indexer]
milestone: M4
blocked_by: [401, 404]
features: [F-LIB-02]
modules: [indexer, reader_ffi]
---

# 405 · Indexer: probe a book (hash, metadata, cover, dominant colour)

## Goal
The per-file work: partial hash, open with the engine, cover JPEG, dominant colour.

## Read first
- docs/modules/indexer.md
- docs/adr/0012-jpeg-covers.md
- packages/reader_ffi/lib/src/cover.dart

## Tasks
- [ ] Vet and add `image` (dependency-vetting skill; note it in PROGRESS). Tests first.
- [ ] dominantColorOf (16-colour quantise, skip near-black/near-white, null when nothing is left) and encodeCoverJpeg; both run in Isolate.run for real covers.
- [ ] probe(path, engine): hash (first/last 64 KB, on an isolate), open, info, cover(400×600), close; title falls back to the file name; unsupported/corrupt/password → typed failure, never a crash.
- [ ] Hash-only fast path: known hash with a cover file → no open.

## Acceptance
- Real-engine tests over fixtures/ (EPUB, PDF, MOBI, FB2, CBZ): title, cover JPEG decodes, colour is non-null for a coloured cover; corrupt.epub and password.pdf are failures.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The orchestrator (T406).
