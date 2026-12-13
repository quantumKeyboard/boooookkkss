# Proposal (from T109): give `BookDocument.outline()` the book id its `Anchor`s need

**Status:** APPLIED 2026-12-14 (option 1). Was blocking: T109 cannot ship `outline()` under the FINAL signature without making up a book id.

## The conflict
- `docs/modules/reader_ffi.md` (FINAL): `Future<List<OutlineItem>> outline();`
- `docs/modules/domain.md` (FINAL): `OutlineItem { int level; String title; Anchor target; }` and
  `Anchor { String bookId; int chapter; int offset; }`. All three `Anchor` fields are required.
- `docs/DESIGN.md` §11: `books(id, partialHash UNIQUE, …)`. `bookId` everywhere else (`progress`, `annotations`,
  `layout_cache`, …) is `books.id`. That is a UUIDv7 the library assigns at import. It cannot be derived from the
  file, and a `BookDocument` (opened by path) never learns it.

So `outline()` can only fill `target.bookId` with a placeholder (`''`, or the partial hash, which is not
`books.id`). Either would end up in progress/annotation rows the first time the reader jumps to a TOC entry.

## What T109 already did (committed, no contract edits)
- C: `lr_outline_get` / `lr_free_outline` (native/libreader/src/lr_find.c), with C tests. Targets are chapter-text
  offsets, so they are the same in every layout.
- Dart: `nativeOutline` (src/native_ops.dart) returns `({int level, String title, int chapter, int offset})`
  records. The test-only `debugRawOutline(BookDocument)` in src/engine.dart is not exported, and
  `test/find_test.dart` tests it.
- Every other T109 item is done: `search`, cover, and C and Dart tests for each libreader.h function.

## Options
1. **(Recommended) `Future<List<OutlineItem>> outline({required String bookId});`**
   - The caller (reader/library) knows the id and passes it through. reader_ffi still knows nothing about
     identity.
   - It is a one-line spec edit, and the implementation is a five-line map over `debugRawOutline`.
2. `ReaderEngine.open(String path, {required String bookId})`, and `BookDocument` carries the id. Heavier, and it
   makes reader_ffi depend on library identity. Only worth it if later engine calls also return `Anchor`s.
3. Change `OutlineItem.target` to a layout-independent `(chapter, offset)` pair without a book id. This edits the
   FINAL domain spec and adds a near-duplicate of `Anchor`.

## To unblock
Pick an option and apply it to `docs/modules/reader_ffi.md`. Then a follow-up session, or T109 reopened, adds the
public `outline()`:
`[for (final e in await debugRawOutline(this)) OutlineItem(level: e.level, title: e.title,
target: Anchor(bookId: bookId, chapter: e.chapter, offset: e.offset))]`, deletes `debugRawOutline`, points
`find_test.dart` at `outline(bookId: 'test')`, and adds a fake override in `app/test/dev/engine_probe_screen_test.dart`.
F-ENG-08's "outline returns entries for an EPUB with a TOC" passes at that point.
