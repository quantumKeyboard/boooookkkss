---
id: 703
title: "Domain: ChapterLengths and charsRead from position samples"
phase: 7
type: feature
status: in-progress
labels: [domain, stats]
milestone: M7
blocked_by: [702]
features: [F-STA-01, F-STA-02]
modules: [stats, domain]
---

# 703 · Domain: ChapterLengths and charsRead from position samples

## Goal
Layout-independent position arithmetic: chars before an anchor, a compact blob of chapter lengths, and the tracker's charsRead with the 60 chars/s clamp.

## Read first
- docs/modules/stats.md 'chars read' and `ChapterLengths`
- docs/CONTEXT.md 'Chapter text'
- packages/domain/lib/src/anchor.dart

## Tasks
- [ ] `ChapterLengths`: `charsBefore(Anchor)` (offset clamped to the chapter, chapter past the end -> total), `total`, `encode`/`decode` (versioned varint blob, rejects corrupt input with a typed error).
- [ ] Tracker samples: `position(anchor, now)` keeps one `(activeAt, anchor)` per `sampleSpacing`; `snapshot(now, lengths:)` computes `charsRead` = sum of forward deltas, each clamped to `maxCharsPerSecond * activeDt`; backwards moves add 0; without `lengths` charsRead is 0 and the samples are kept; with `lengths` they fold into a counter.
- [ ] Tests: smooth reading at 20 chars/s counts fully; a TOC jump of 50,000 chars in 1 s adds <= 60; reading backwards then forwards; a pause with a position change after it (dt of 0 active) adds ~0; lengths arriving late give the same total as lengths known from the start; round-trip and corruption tests for the blob; property: `charsBefore` is monotonic in the anchor.

## Acceptance
- charsRead is the same whether lengths are known at the start or arrive later; jumps cannot inflate it.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Reading the book's text (707).
