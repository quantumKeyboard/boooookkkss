---
id: 406
title: "Indexer: LibraryIndexer with parallel probing and identity-preserving moves"
phase: 4
type: feature
status: done
labels: [indexer]
milestone: M4
blocked_by: [403, 405]
features: [F-LIB-02]
modules: [indexer, data]
---

# 406 · Indexer: LibraryIndexer with parallel probing and identity-preserving moves

## Goal
scan / scanAll / watch / events over the repo (docs/modules/indexer.md Public API).

## Read first
- docs/modules/indexer.md
- docs/modules/data.md

## Tasks
- [x] Tests first with the real engine and an in-memory database.
- [x] scan(root): walk → diff against filesOfRoot → probe changed files with N engines → upsertIndexed / touchFile → markGone; progress events; duplicates and errors in the report.
- [x] Move between folders and rename keep the id; delete → presence cloud; restore → local; unchanged rescan reads no file; two scans of one root are serialised.
- [x] Desktop watcher (`watcher` package, authentic dart.dev publisher; note it in PROGRESS): debounced rescan; unwatch/dispose stop it.

## Acceptance
- Identity, gone/restore, unchanged-rescan and duplicate tests green; a fake engine factory proves N engines are started and disposed.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The 1,000-book budget (T407); UI.
