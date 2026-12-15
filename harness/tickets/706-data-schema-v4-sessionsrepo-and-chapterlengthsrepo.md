---
id: 706
title: "Data: schema v4, SessionsRepo and ChapterLengthsRepo"
phase: 7
type: feature
status: in-progress
labels: [data, stats]
milestone: M7
blocked_by: [701, 703]
features: [F-STA-01, F-STA-02]
modules: [stats, data]
---

# 706 · Data: schema v4, SessionsRepo and ChapterLengthsRepo

## Goal
Persist sessions (through the op sink) and the device-local chapter-lengths table.

## Read first
- docs/modules/stats.md 'data additions'
- docs/modules/data.md (Phase 6 migration as a model)
- packages/data/lib/src/tables.dart

## Tasks
- [ ] Table `book_chapter_lengths`, migration v3 -> v4, `schema_v4` generated test and a migration test from v3.
- [ ] `SessionsRepo.save` upsert with merge semantics (never writes a smaller row over a larger), `emitOp` flag through `OpSink`, `watchAll` / `watchBook` (live rows, newest first); `deviceId` filled from the database.
- [ ] `ChapterLengthsRepo` get/save/watchComplete; a complete save sets `books.charCount` without an op.
- [ ] Tests in memory: streams re-emit on save, checkpoint then final, a smaller save is ignored, tombstoned rows hidden, partial then complete.

## Acceptance
- Repo and migration tests pass; the data module spec stays consistent.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Wiring into the app (707, 708).
