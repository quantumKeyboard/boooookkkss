---
id: 103
title: "libreader: worker pool, async tile render, cancellation"
phase: 1
type: feature
status: in-progress
labels: [native, engine]
milestone: M1
blocked_by: [102]
features: [F-ENG-02]
modules: [libreader]
---

# 103 · libreader: worker pool, async tile render, cancellation

## Goal
Render tiles off-thread with cloned contexts and shared display lists; post results to a Dart port.

## Read first
- native/libreader/include/libreader.h
- docs/modules/libreader.md

## Tasks
- [x] Worker threads with `fz_clone_context`; per-document mutex; per-page `fz_display_list` LRU cache.
- [x] `lr_render_tile_async`, `lr_cancel`, `lr_free_pixels`, `lr_render_cover`.
- [x] `invert_text` handling using image blocks.
- [x] Posting via `Dart_PostCObject_DL` — in C tests, compile with a test shim that captures posted messages instead (`LR_TEST_POST` define).
- [x] C tests: render a tile from every fixture; cancel 100 queued requests and assert all report LR_E_CANCELLED; allocation counter returns to zero.

## Acceptance
- verify --native passes; allocation counter balanced; no data races under a 4-thread stress test (repeat 3×).

## Verify
```bash
bash scripts/verify.sh --native
```

## Out of scope
- Dart side (104/105)
