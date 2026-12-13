---
id: 105
title: "reader_ffi: renderTile → ui.Image via NativePort"
phase: 1
type: feature
status: in-progress
labels: [ffi, engine]
milestone: M1
blocked_by: [103, 104]
features: [F-ENG-03]
modules: [reader_ffi]
---

# 105 · reader_ffi: renderTile → ui.Image via NativePort

## Goal
Async tile rendering from Dart with cancellation, producing ui.Image without an extra copy.

## Read first
- docs/modules/reader_ffi.md
- docs/DESIGN.md §7.2

## Tasks
- [x] `TileRequestHandle` with `image` future and `cancel()`; a single `ReceivePort` dispatching by request id.
- [x] Build `ui.Image` with `ui.ImmutableBuffer.fromUint8List` over the native pixels view + `ui.ImageDescriptor.raw`; call `lr_free_pixels` after decode.
- [x] `cover()` implemented on a helper isolate.
- [x] Tests: render a tile per fixture, assert size; cancel storm test; leak check via engine-exposed allocation counter.

## Acceptance
- F-ENG-03 acceptance met.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Tile cache / scroll view (Phase 3)
