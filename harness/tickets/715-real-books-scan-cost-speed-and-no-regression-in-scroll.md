---
id: 715
title: "Real books: scan cost, speed and no regression in scroll"
phase: 7
type: chore
status: in-progress
labels: [stats, perf]
milestone: M7
blocked_by: [707, 708, 714]
features: [F-STA-02]
modules: [stats, reader]
---

# 715 · Real books: scan cost, speed and no regression in scroll

## Goal
Measure what the background scan and the recorder cost on real books and fix anything over budget.

## Read first
- DESIGN 12 (scroll: no frame > 32 ms)
- app/integration_test/ scroll perf tests from Phase 3
- packages/reader_ffi/test/real_*

## Tasks
- [ ] Record in PROGRESS: scan time of P&P (EPUB), a 300+ page PDF and the largest fixture, on Windows and the emulator; open-to-first-page with and without the scan running; the worst frame of the 30 s scroll test while the scan runs.
- [ ] If a budget is missed, lower the scan priority (longer yield, scan only after the first scroll settles) and re-measure. The ChapterLengths of the real books must match across two font sizes.

## Acceptance
- No budget of DESIGN 12 regresses; numbers recorded.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Optimising the engine.
