import 'package:boooookkkss/features/reader/page_geometry.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Page 0 of every chapter is blank (like P&P's page 0); counts page-text calls.
final class _BlankFirstPages extends FakeBookDocument {
  _BlankFirstPages() : super(chapters: 2, pagesPerChapter: 3);

  var textCalls = 0;

  @override
  Future<PageText> pageText(int page) async {
    textCalls++;
    if (page % pagesPerChapter == 0) {
      return PageText(glyphs: const [], imageBlocks: const []);
    }
    // Offsets restart after the blank page: page 1 of a chapter holds 0..99, page 2 holds 100..199.
    final t = await super.pageText(page);
    return PageText(
      glyphs: [
        for (final g in t.glyphs)
          Glyph(
            codeUnit: g.codeUnit,
            chapter: g.chapter,
            offset: g.offset - glyphsPerPage,
            box: g.box,
          ),
      ],
      imageBlocks: const [],
    );
  }

  @override
  Future<int> chapterLength(int chapter) async => 2 * glyphsPerPage;
}

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  Future<String> bookId() async => (await db.books.ensureOpened(
    partialHash: 'h',
    format: BookFormat.epub,
    localPath: '/b',
    sizeBytes: 1,
  )).id;

  DocPageGeometry geometry(FakeBookDocument doc, String id) => DocPageGeometry(
    doc: doc,
    bookId: id,
    signature: 'sig',
    pageCount: doc.pageCount,
    cache: db.layoutCache,
  );

  test('a chapter table crops each page to its glyphs', () async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 500);
    final g = geometry(doc, await bookId());
    final t = await g.chapter(1);
    expect(t.firstPage, 4);
    expect(t.pages, hasLength(4));
    expect(t.pages.map((p) => p.firstOffset), [0, 100, 200, 300]);
    expect(t.pages.first.contentTop, 10);
    expect(t.pages.first.contentBottom, closeTo(500, 1e-9));
    expect(t.contentHeight, closeTo(4 * 490, 1e-6));
  });

  test('blank pages have no height and take the next text offset', () async {
    final doc = _BlankFirstPages();
    final g = geometry(doc, await bookId());
    final t = await g.chapter(0);
    expect(t.pages.map((p) => p.firstOffset), [0, 0, 100]);
    expect(t.pages.first.height, 0);
    expect(t.pageForOffset(0), 1);
  });

  test('tables are built once and then read from the layout cache', () async {
    final id = await bookId();
    final doc = _BlankFirstPages();
    final first = await geometry(doc, id).chapter(1);
    final calls = doc.textCalls;
    expect(calls, 3);
    final again = await geometry(
      doc,
      id,
    ).chapter(1); // a new geometry: the next open
    expect(again, first);
    expect(doc.textCalls, calls);
  });

  test('locate and anchorAt are inverse on glyph tops', () async {
    final doc = FakeBookDocument(
      contentTop: 10,
      contentBottom: 510,
    ); // 5 pt per glyph line
    final g = geometry(doc, await bookId());
    final loc = await g.locate(
      const Anchor(bookId: 'x', chapter: 2, offset: 130),
    );
    expect(
      loc.page,
      9,
    ); // chapter 2 starts at page 8; offset 130 is on its second page
    expect(loc.y, closeTo(30 * 5, 1e-9));
    final back = await g.anchorAt(loc.page, loc.y);
    expect((back.chapter, back.offset), (2, 130));
  });

  test('anchorAt below the last glyph gives the next page start', () async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final g = geometry(doc, await bookId());
    final a = await g.anchorAt(5, 999);
    expect((a.chapter, a.offset), (1, 200));
    final end = await g.anchorAt(7, 999); // last page of chapter 1
    expect((end.chapter, end.offset), (1, 400));
  });

  test('fixed layout: a page is a chapter and is not cropped', () async {
    final doc = FakeBookDocument(format: BookFormat.pdf, pagesPerChapter: 1);
    final g = geometry(doc, await bookId());
    final t = await g.chapter(2);
    expect(t.firstPage, 2);
    expect(t.pages.single.contentTop, 0);
    expect(t.pages.single.contentBottom, 600);
  });
}
