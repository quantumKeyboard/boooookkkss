# ADR 0009 — Continuous scroll: paged layout + page-offset table, not tall pages

**Status:** accepted · 2026-12-13 · decides DESIGN §7.3 (spike T110)

## Decision
**Fall back.** Reflowable books use normal pagination at the **viewport size**, plus a cached per-chapter
**page-offset table** (DESIGN §8.3 rule 2). Continuous scroll stacks those pages vertically. The tall-page layout,
where each chapter is one very tall page, is **not adopted**.

- One layout per layout signature serves both continuous and paged mode, so switching mode costs no relayout.
- A chapter's offset table stores three things per page: the first glyph's chapter offset, the content top and the
  content bottom. One page-text pass over the chapter yields all three, and it is the pass timed below. The table is
  built lazily, per chapter, on a background isolate, and kept in `layout_cache`. Anchor → position is a binary
  search for the page, then that page's content top and glyphs.
- Continuous mode crops each page to its content box when stacking. Pages never split a line, so a join is
  *expected* to leave a gap of at most about one line. This was not measured.
  - Desktop pages end 0–130 pt short of the page height (e.g. 730 and 828 against about 854). Forced breaks and
    widow/orphan rules may leave larger gaps.
  - Phase 3 must check that the cropped page heights of a chapter add up to its tall-page content height (P&P
    chapter 11: 15,491.6 pt phone, 12,057.7 pt desktop).

## Why
**Setup.** Release build on the Windows dev machine, MuPDF 1.28.7. Book: `fixtures/pride-and-prejudice.epub`, the
largest EPUB fixture (17 spine items, 733,176 UTF-16 units, longest chapter 57,079).

No fixture has a long chapter, so `lr_bench` also writes the same text two other ways:
- **ONE:** one spine item with a `<p>` per paragraph (2,418), standing for a book without a chapter split.
- **TXT:** one `.txt`, which MuPDF turns into a single `<pre>` block (`source/html/txt.c`).

**Device and method.** Phone: 400 pt wide, 12 pt font, tiles 1200×512 px (3 px/pt). Each configuration runs in its
own process. "Cold" means the first tile on a freshly opened and laid-out document, median of 3 documents. "Warm" is
the median of 7 re-renders of the same tile.

| Phone, 400 pt | EPUB paged 700 | EPUB tall 1e5 | EPUB tall 1e6 | ONE paged 700 | ONE 3000 | ONE tall 1e6 | TXT paged 700 | TXT 3000 | TXT tall 1e6 |
|---|---|---|---|---|---|---|---|---|---|
| `lr_layout` (all chapters) | 71 ms | 68 ms | 82 ms | 73 ms | 70 ms | 76 ms | 66 ms | 77 ms | 77 ms |
| pages | 335 | 21 | 21 | 362 | 78 | 1 | 395 | 84 | 1 |
| peak working set after layout | 22 MB | 22 MB | 22 MB | 22 MB | 22 MB | **77 MB** | 21 MB | 22 MB | **92 MB** |
| page text, longest chapter | 50 ms | 50 ms | 54 ms | 510 ms | 444 ms | 454 ms | 1.47 s | 0.49 s | **24.6 s** |
| page text, every page (eager table) | 0.65 s ¹ | 0.65 s ¹ | 0.65 s ¹ | 0.32 s ¹ | 0.24 s ¹ | 0.10 s ¹ | 0.82 s ¹ | 0.29 s ¹ | 0.17 s ¹ |
| private MB after that | 52.3 | 63.6 | 65.6 | 52.5 | 57.3 | 69.8 | 51.2 | 52.9 | 66.3 |
| cold tile, end of longest chapter | 2.7 ms | 12.8 ms | 13.8 ms | 3.8 ms | 3.3 ms | **141 ms** | 7.1 ms | 5.7 ms | **12.5 s** |
| warm tile, same place | 1.3 ms | 1.3 ms | 1.4 ms | 2.6 ms | 2.6 ms | 2.3 ms | 4.0 ms | 2.6 ms | 92 ms |
| first tile on 8 pages (fresh doc) | 23 ms | 75 ms | 79 ms | 30 ms | 41 ms | 141 ms (1 p) | 41 ms | 72 ms | 13.1 s (1 p) |
| private MB after those tiles | 35.8 | 42.1 | 41.5 | 31.9 | 33.2 | 49.9 | 32.0 | 34.1 | 52.3 |

¹ Partly warm: the longest-chapter pass just read some of these pages (25 of 335 for the EPUB; all of them for ONE
and TXT).

Other runs:
- **Desktop** (700 pt, 14 pt), EPUB paged 900 vs tall 1e5. Layout: 73 vs 68 ms. Pages: 212 vs 21. Cold end tile:
  5.0 vs 13.8 ms. Text of every page: 0.61 vs 0.65 s. Private memory after that: 52.9 vs 65.7 MB.
- ONE tall 1e5: 3 pages, cold tile 18 ms. TXT tall 1e5: 3 pages, cold tile 423 ms, page text 7.6 s.
- Cold-tile min/max stayed within 30% of the median, and mostly within 10%.

What the numbers say:
1. **Layout costs the same at every page height** (about 65–80 ms). MuPDF flows each chapter once, and the page
   height only places page breaks. Tall pages save nothing at layout time.
2. **"One page per chapter" doesn't hold, and tall pages carry huge blank space.** MuPDF honours forced page breaks.
   P&P's chapter 1 has 4 of them, so at 1e5 its five pages have content bottoms of 410, 220, 595, 125 and 8,026 pt.
   Four of those pages are about 99,600 pt of blank each. The reader would have to crop every page to its content
   anyway, which is what the paged design does.
3. **The page size doesn't give the content height.** `lr_page_size` returns the layout height (400 × 100,000), not
   the chapter's height. Finding a chapter's scroll extent therefore needs its page text. The same is true of the
   fallback once pages are cropped: a chapter's extent is known only after its offset-table pass. So this item
   doesn't separate the two approaches on its own. It removes tall pages' supposed advantage of "free" extents.
4. **Float drift on later tall pages.** Page *k* starts at y = *k* × page height. At 1e6, P&P chapter 1's fifth page
   starts at y = 4e6, where one float step is 0.25 pt. Rounding piles up line by line: its content bottom is
   8,069 pt at 1e6 but 8,026 pt at 1e5 (43 pt), and page 3 moved by about 1 pt. On a chapter's first page content stays
   below about 250,000 pt (a float step of about 0.016 pt), and no drift showed there.
5. **No height cap.** Pages per chapter = `ceil(content height / page height)` (`epub-doc.c count_laid_out_pages`). A
   chapter taller than the page height splits; ONE and TXT did at 1e5 (3 pages, the first two full to about 99,950 pt).
   MuPDF's own no-pagination mode (`h == 0` in `fz_layout_html`) can't be reached: `fz_layout_document` maps `h <= 0`
   to its default, and `lr_layout` rejects it.
6. **Tall pages cost scales with chapter length; paged cost stays bounded per page.**
   - Normal EPUB chapters: tall is only mildly worse. The first tile of a chapter is about 13 ms instead of 3–5 ms,
     because its display list covers the whole chapter. That adds about 6–13 MB (8 cache slots of whole chapters).
     Warm tiles are equal.
   - A book without a chapter split (ONE): the first tile takes 141 ms instead of 3.8 ms. Peak memory after layout
     is 77 MB instead of 22 MB, and one cached display list holds about 18 MB.
   - A single giant text block (TXT `<pre>`) hits a quadratic MuPDF path. `fz_grow_text_span` grows an array by only
     36 entries at a time, and the whole block becomes one display-list node. Tall: 12.5 s first tile, 92 ms warm,
     24.6 s page text. Paged limits each page's share: 5–7 ms and 1.5 s.
   - Tiles render on worker threads, so none of this drops UI frames. It shows up as blank tiles while scrolling,
     and as a first page that is slow to appear (§12: < 1.5 s first open).
7. **The offset table is cheap.** Page text costs about 38 ms per chapter on average (0.65 s for the whole book, 50 ms
   for the longest chapter). It is computed once per layout signature, lazily.
   - Bounded tall pages (3000 pt) were within noise for normal content: first tiles 2.8 vs 2.7 ms, whole book 0.65 s.
   - On ONE they read text 13% faster (444 vs 510 ms), and on TXT 3× faster (0.49 vs 1.47 s).
   - That isn't enough to justify a second layout signature for scroll mode.

## Consequences
- DESIGN §8.3 rule 1 ("anchors map straight to scroll offsets") no longer applies. Rule 2 (offset table keyed by
  layout signature) is the mechanism. Phase 3's reader is built on rule 2.
- `lr_layout` keeps taking a viewport-sized page, so no API change is needed. The FINAL `libreader.h` comment on
  `page_height_pt` still says "use a very large value for tall page continuous mode". Correct it at the next allowed
  contract edit; it was not edited here.
- **Follow-up, closed by ADR 0011 (TXT dropped, reference layout unchanged):** the chapter-text reference layout (`lr_text.c`, `LR_REF_PAGE_W/H = 100000`) is
  itself a tall page. On TXT, `lr_chapter_length` took 8.6–12.7 s; on ONE and the EPUB it took about 0.33 s. This is
  the giant-block path in item 6, so it matters only if TXT (DESIGN §3: "to verify") ships. Chapter offsets are
  defined by the reference layout, so any fix changes offsets. Do it before Phase 3 persists anchors, or drop TXT.
- Numbers are from a desktop CPU. Expect Android to be several times slower, which makes per-chapter costs worse,
  not better. Re-measure on the S25+ before M3.
- **Measured in the app (T317, 2026-12-14; profile builds; P&P, 609 KB EPUB).**

  | | Windows (desktop CPU) | Emulator (bk_pixel, x86_64) |
  |---|---|---|
  | First open → first page / first tile | 730–780 / 770–830 ms | 1132 / 1200 ms |
  | Cached-layout reopen → first page | 398–455 ms | 501 ms |
  | PDF (text-outline.pdf) first open → first page / tile | 190–205 / 210–225 ms | 235–267 / 267–300 ms |

  The 1.5 s first-open budget holds on both. The 400 ms cached budget is missed by up to ~100 ms. About 160 ms of every
  open is `lr_doc_open` laying the book out at MuPDF's default size, which is then thrown away; see
  `harness/proposals/317-open-without-default-layout.md`. The emulator has no S25+ numbers: re-measure on the phone.
- **Scroll (T317, `integration_test/scroll_perf_test.dart`, 30 s at 1000 px/s).** Windows profile: EPUB (P&P) and a
  60-page PDF, worst frame 3–22 ms (build ≤ 4 ms), tile cache peak 149.9 MB of 150 MB. On the emulator, P&P's raster p50
  is 16 ms with spikes to 395 ms. The emulator renders through a GLES translator on the host GPU, so this is no stand-in
  for a phone; the S25+ run is the owner's check.
- **Crop check (T307, re-run in T317).** Cropped page heights exceed the tall page by 2.8–3.0 pt per page join (P&P
  chapter 11, desktop and phone sizes, Windows and Android fonts). Glyph boxes are taller than the line pitch, so each cut
  counts that overlap twice. Nothing is lost or clipped.
- Reproduce: `bash native/scripts/bench_layout.sh`. It builds `lr_bench` in Release and writes the raw key=value
  output to `native/libreader/build/bench/`. `lr_bench` is test-build only and never runs under CTest.
