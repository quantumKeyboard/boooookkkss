---
id: 404
title: "Indexer: scan a folder for supported files"
phase: 4
type: feature
status: done
labels: [indexer]
milestone: M4
blocked_by: [402]
features: [F-LIB-01]
modules: [indexer]
---

# 404 · Indexer: scan a folder for supported files

## Goal
scanFolder: the walk that turns a root into FoundFile entries with shelf paths (docs/modules/indexer.md Rules).

## Read first
- docs/modules/indexer.md
- docs/adr/0011-drop-txt.md

## Tasks
- [x] Make indexer a Flutter package that depends on domain, data, reader_ffi (workspace). Tests first.
- [x] scanFolder(rootPath) runs in an isolate; extension filter (no TXT), hidden/`$` folders and folder symlinks skipped, unreadable folders recorded not thrown, shelfPath with '/' separators on Windows, mtime in ms.
- [x] ScanReport, ScanError, FoundFile, IndexerConfig, IndexEvent types.

## Acceptance
- Tests over a temp tree: depth 4, mixed case extensions, TXT ignored, hidden folder ignored, unreadable folder reported.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Hashing and opening (T405).
