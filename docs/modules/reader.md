# Module: reader (app feature) — DRAFT (finalise at Phase 3 kickoff)

**Path:** `app/lib/features/reader/` · **Depends on:** reader_ffi, domain, data, design_system

- `ReaderController` (Riverpod): opens doc, applies layout (tall-page or paged per ADR 0009 from ticket 110), tracks position as `Anchor`.
- `TileScrollView`: virtualised `CustomScrollView` of tiles; prefetch ±1 viewport; MB-capped LRU `TileCache`.
- Paged mode: `PageView` over pages.
- Header (title, `A`, `×`), `ReaderSheet` (sun/moon, font row, size slider, spacing/margins).
- Selection layer using `PageText` glyph boxes; overlay painter for highlights + vocab underlines.
- TOC sheet, search sheet, go-to.
