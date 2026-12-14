---
id: 308
title: "Tile cache (MB-capped LRU) and tile widget"
phase: 3
type: feature
status: todo
labels: [reader, perf]
milestone: M3
blocked_by: [306]
features: [F-RDR-01]
modules: [reader, reader_ffi]
---

# 308 · Tile cache (MB-capped LRU) and tile widget

## Goal
Decoded tiles in an LRU capped in MB, and a widget that paints one page from its tiles.

## Read first
- docs/modules/reader.md (TileCache)
- DESIGN §7.2, §12

## Tasks
- [ ] `TileCache` (150 MB desktop / 100 MB Android; disposes evicted images; Android clear on `paused`); unit tests incl. the cap.
- [ ] `PageTiles` widget: ~512 px tiles at device pixel ratio, requests via `renderTile`, cancels on dispose, placeholder in theme background.
- [ ] Debug overlay or log of cache bytes for the integration test (T317).

## Acceptance
- Cache never exceeds its cap in a test that inserts more than the cap.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Scroll view (T309).
