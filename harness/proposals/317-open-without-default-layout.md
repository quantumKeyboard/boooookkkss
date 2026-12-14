# Proposal (from T317): `lr_doc_open` stops laying a reflowable book out at MuPDF's default size

**Status:** APPLIED 2026-12-14 by T401 (approved the same day: owner took the default). To be implemented by a ticket written at the Phase 4 kickoff;
that ticket may make the `libreader.h` comment edit below.

**Also needed:** `lr_render_cover` and anything else that reads pages before the app's first `lr_layout` (the Phase 4
library scan renders covers) must lay the document out on demand at the default size.

## The problem
DESIGN §12 wants a cached-layout open under 400 ms. On P&P (609 KB EPUB) in profile builds it takes
**~400–490 ms on Windows** and **~500 ms on the emulator** (first page shown). Probed on Windows (profile):

| Step | ms |
|---|---|
| `engine.open` (`lr_doc_open`) | ~160 |
| `doc.layout` at the viewport (`lr_layout`) | ~220 |
| locate the saved anchor, first tiles | ~50–100 |

`lr_doc_open` calls `load_page_table` (`lr_doc.c`), which makes MuPDF lay the whole book out at its default page size to
count pages. The reader then lays it out again at the viewport. So every open of a reflowable book pays for two full
layouts, and the first one is thrown away.

## Change
In `libreader.h` (FINAL), the comment on `lr_doc_info.page_count` becomes: "for the current layout; 0 for a reflowable
document until the first `lr_layout`". `lr_doc_open` skips `load_page_table` for reflowable documents. Every call that maps
pages (`lr_location_to_page`, `lr_render_tile_async`, page text) already returns `LR_E_RANGE` while there is no page table,
as after a failed layout.

In `docs/modules/reader_ffi.md`, `DocInfo.pageCount` documents the same thing. The app already lays out before it uses
pages. The detail screen (Phase 4) must not show a page count before it has laid the book out.

## Expected gain
About 150 ms per open of a reflowable book. P&P cached open would drop to about 250–330 ms, within budget. First open
drops by the same amount.

## Tests
- C: `open_does_not_layout_reflowable` (page_count 0, `lr_location_to_page` → `LR_E_RANGE` until `lr_layout`).
- Existing open/layout tests updated where they read `page_count` straight after open.
