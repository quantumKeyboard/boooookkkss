---
id: 407
title: "Indexer budget: 1,000 generated books in under 60 s"
phase: 4
type: feature
status: todo
labels: [indexer, perf]
milestone: M4
blocked_by: [406]
features: [F-LIB-02]
modules: [indexer]
---

# 407 · Indexer budget: 1,000 generated books in under 60 s

## Goal
The DESIGN §12 library-scan budget, enforced by a test that generates its own library.

## Read first
- docs/DESIGN.md §12
- docs/modules/indexer.md

## Tasks
- [ ] Test support: a tiny EPUB writer (stored zip, valid CRCs, unique text and a cover colour per book) and a one-page PDF writer; 1,000 files over ~40 nested folders in a temp dir, deleted afterwards, never committed.
- [ ] Budget test: full scan < 60 s, unchanged rescan < 5 s, report counts correct, 1,000 distinct ids, all with covers; log the real timings.
- [ ] If the budget fails, profile (diagnosing-bugs) and fix the cause: engine count, isolate churn, DB transaction batching.

## Acceptance
- The budget test passes on this machine and prints elapsed times; PROGRESS records them.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Real-book timings on the phone.
