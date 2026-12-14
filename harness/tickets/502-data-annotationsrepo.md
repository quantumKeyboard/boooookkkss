---
id: 502
title: "Data: AnnotationsRepo"
phase: 5
type: feature
status: todo
labels: [data, annotations]
milestone: M5
blocked_by: [501]
features: [F-ANN-01, F-ANN-03]
modules: [annotations, data]
---

# 502 · Data: AnnotationsRepo

## Goal
`AppDatabase.annotations` over the existing v1 `annotations` table (no migration).

## Read first
- docs/modules/annotations.md 'data additions'
- docs/modules/data.md
- packages/data/lib/src/repos.dart

## Tasks
- [ ] Tests first (in-memory): add/update/delete (tombstone, skipped by reads), `watchChapter` includes ranges crossing the chapter, `watchBook` order, `changes` emits book ids.
- [ ] Writes go through OpSink; `updatedAt` kept in `hlc` (ms string) until Phase 8.

## Acceptance
- Repo tests pass; schema unchanged (schema tests still green).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Sync (Phase 8).
