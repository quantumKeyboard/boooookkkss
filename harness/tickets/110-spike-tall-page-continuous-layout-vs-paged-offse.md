---
id: 110
title: "Spike: tall-page continuous layout vs paged + offset table"
phase: 1
type: spike
status: in-progress
labels: [engine, perf]
milestone: M1
blocked_by: [108]
features: [F-ENG-07]
modules: [libreader, reader_ffi]
---

# 110 · Spike: tall-page continuous layout vs paged + offset table

## Goal
Decide DESIGN §7.3 with numbers.

## Read first
- docs/DESIGN.md §7.3, §8.3, §12

## Tasks
- [x] Benchmark on the longest EPUB: (a) layout with page height 100,000 pt (one page per chapter?) — measure layout time, page count, memory, tile render time near the end of a long chapter; (b) normal pagination + building the per-chapter page-offset table.
- [x] Check: does MuPDF actually put each chapter on one page in (a)? Any height cap?
- [x] Write `docs/adr/0009-continuous-layout.md` with the table of numbers and the decision (new ADR — allowed).

## Acceptance
- ADR 0009 exists with measurements for both approaches and a clear decision.

## Verify
```bash
cat docs/adr/0009-continuous-layout.md
```

## Out of scope
- Implementing the reader (Phase 3)
