---
id: 305
title: "data: Books, Progress, Settings, LayoutCache repos"
phase: 3
type: feature
status: in-progress
labels: [data]
milestone: M3
blocked_by: [304]
features: [F-RDR-03, F-RDR-05]
modules: [data]
---

# 305 · data: Books, Progress, Settings, LayoutCache repos

## Goal
The four Phase 3 repositories over drift.

## Read first
- docs/modules/data.md

## Tasks
- [ ] `BooksRepo` (ensureOpened idempotent by hash, UUIDv7 ids, book_files row, watchRecent).
- [ ] `ProgressRepo`, `SettingsRepo` with streams.
- [ ] `LayoutCacheRepo` with prune(keep: 3).
- [ ] Synced writes call the OpSink (test with a recording sink).

## Acceptance
- Every repo method tested on in-memory drift, streams included.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Annotations, sessions, vocab repos (later phases).
