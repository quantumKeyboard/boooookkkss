---
id: 508
title: "Anchors survive relayout: verification, re-anchoring and the relayout matrix"
phase: 5
type: feature
status: done
labels: [app, reader, annotations]
milestone: M5
blocked_by: [504, 503]
features: [F-ANN-02]
modules: [annotations, reader, reader_ffi]
---

# 508 · Anchors survive relayout: verification, re-anchoring and the relayout matrix

## Goal
Phase 5 note 1: prove highlights stay on the same text at several font sizes, margins and themes on an EPUB, a PDF and a one-chapter book; wire ADR 0004's fallback.

## Read first
- docs/modules/annotations.md 'Anchors'
- docs/adr/0004-text-anchors.md

## Tasks
- [x] On first load of a chapter's annotations, compare each quote with the chapter text; re-anchor mismatches with `reanchor` (same chapter, then ±1) and write them back; mark the lost ones orphaned.
- [x] reader_ffi test (real engine): a range's page glyphs spell its quote at sizes 12/18/26, margins 16/44, Ink/Paper CSS on P&P, the one-chapter EPUB and text-outline.pdf.
- [x] Test: an annotation with shifted offsets is re-anchored to its quote.

## Acceptance
- Tests pass on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
