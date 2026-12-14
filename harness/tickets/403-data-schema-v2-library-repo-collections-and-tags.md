---
id: 403
title: "Data: schema v2, library repo, collections and tags"
phase: 4
type: feature
status: done
labels: [data]
milestone: M4
blocked_by: [402]
features: [F-LIB-01, F-LIB-02, F-LIB-06]
modules: [data]
---

# 403 · Data: schema v2, library repo, collections and tags

## Goal
Everything the indexer and the library screens need from the database (docs/modules/data.md 'Phase 4 additions').

## Read first
- docs/modules/data.md
- packages/data/lib/src/tables.dart
- packages/data/lib/src/repos_impl.dart
- packages/data/drift_schemas/

## Tasks
- [x] Schema v2 with a real migration step (watched_roots; book_files.rootId + mtimeMs); dump schema_v2 and generate the migration test; v1 → v2 test keeps rows.
- [x] LibraryRepo (roots, filesOfRoot, upsertIndexed, markGone, touchFile, watchEntries, watchShelves), CollectionsRepo, TagsRepo with tombstone deletes; all through the OpSink.
- [x] upsertIndexed: new hash → UUIDv7; known hash → same id (a move updates shelfPath and the file row); title/author fill only null columns; cover/colour update when given.
- [x] ensureOpened keeps working for picker-opened books and does not detach a root's book.
- [x] Streams re-emit on changes (tests with in-memory drift).

## Acceptance
- data tests green incl. schema and migration; every new repo behaviour covered.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- UI; the indexer.
