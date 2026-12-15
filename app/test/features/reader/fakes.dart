import 'dart:async';
import 'dart:ui' as ui;

import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// An engine whose documents are [FakeBookDocument]s made by [make].
final class FakeReaderEngine implements ReaderEngine {
  FakeReaderEngine({FakeBookDocument Function(String path)? make})
    : make = make ?? ((_) => FakeBookDocument());

  final FakeBookDocument Function(String path) make;
  final opened = <String>[];
  final fonts = <String>[];
  var disposed = false;

  @override
  Future<BookDocument> open(String path) async {
    opened.add(path);
    return make(path);
  }

  @override
  Future<void> registerFont({
    required String family,
    required String path,
    bool bold = false,
    bool italic = false,
  }) async => fonts.add(family);

  @override
  Future<void> dispose() async => disposed = true;
}

/// A reflowable book: [chapters] chapters of [pagesPerChapter] pages, each page [pageW]×[pageH] pt with
/// text from [contentTop] to [contentBottom] and [glyphsPerPage] glyphs.
base class FakeBookDocument implements BookDocument {
  FakeBookDocument({
    this.format = BookFormat.epub,
    this.title = 'Fake Book',
    this.author = 'A. Writer',
    this.chapters = 3,
    this.pagesPerChapter = 4,
    this.glyphsPerPage = 100,
    this.contentTop = 10,
    this.contentBottom = 500,
    this.emptyPages = const {},
    this.text,
  });

  /// The chapter text of each chapter (else every character is 'a'). A space becomes a separator glyph with an
  /// empty box, as libreader reports them.
  final String Function(int chapter)? text;

  /// When set, page text fails as libreader's does for a page of an older layout (LR_E_RANGE after a relayout).
  bool failPageText = false;

  /// When set, page text takes this long (fake time), as the engine's does: other frames happen meanwhile.
  Duration? pageTextDelay;

  /// Pages with no text at all (e.g. a blank page 0).
  final Set<int> emptyPages;

  final BookFormat format;
  final String? title;
  final String? author;
  final int chapters;

  /// Settable: a later [layout] then reports the new page count (a smaller font → fewer pages).
  int pagesPerChapter;
  final int glyphsPerPage;
  final double contentTop;
  final double contentBottom;
  double pageW = 400, pageH = 600;
  var closed = false;
  final layouts = <LayoutParams>[];
  final tiles = <TileRequest>[];

  int get pageCount => chapters * pagesPerChapter;

  @override
  DocInfo get info => DocInfo(
    format: format,
    reflowable: format != BookFormat.pdf,
    chapterCount: chapters,
    pageCount: pageCount,
    hasTextLayer: true,
    title: title,
    author: author,
  );

  @override
  Future<int> layout(LayoutParams p) async {
    layouts.add(p);
    pageW = p.pageWidthPt;
    pageH = p.pageHeightPt;
    return pageCount;
  }

  @override
  Future<Location> pageToLocation(int page) async => Location(
    chapter: page ~/ pagesPerChapter,
    pageInChapter: page % pagesPerChapter,
  );

  @override
  Future<int> locationToPage(Location loc) async =>
      loc.chapter * pagesPerChapter + loc.pageInChapter;

  @override
  Future<ui.Size> pageSize(int page) async => ui.Size(pageW, pageH);

  @override
  TileRequestHandle renderTile(TileRequest r) {
    tiles.add(r);
    return FakeTileHandle(r.w, r.h);
  }

  @override
  Future<PageText> pageText(int page) async {
    if (pageTextDelay case final delay?) await Future<void>.delayed(delay);
    if (failPageText) {
      throw ReaderException(
        ReaderError.range,
        'lr_page_text_get: page $page out of range',
      );
    }
    final inChapter = page % pagesPerChapter;
    final chapter = page ~/ pagesPerChapter;
    final lineH = (contentBottom - contentTop) / glyphsPerPage;
    if (emptyPages.contains(page)) {
      return PageText(glyphs: const [], imageBlocks: const []);
    }
    return PageText(
      glyphs: [
        for (var i = 0; i < glyphsPerPage; i++)
          if (_unit(chapter, inChapter * glyphsPerPage + i) case final unit)
            Glyph(
              codeUnit: unit,
              chapter: chapter,
              offset: inChapter * glyphsPerPage + i,
              box: unit == 0x20
                  ? Rect(
                      left: 20,
                      top: contentTop + i * lineH,
                      right: 20,
                      bottom: contentTop + i * lineH,
                    )
                  : Rect(
                      left: 20,
                      top: contentTop + i * lineH,
                      right: 30,
                      bottom: contentTop + (i + 1) * lineH,
                    ),
            ),
      ],
      imageBlocks: const [],
    );
  }

  int _unit(int chapter, int offset) {
    final t = text?.call(chapter);
    if (t == null || offset >= t.length) return 0x61;
    return t.codeUnitAt(offset);
  }

  @override
  Future<String> chapterTextRange(int chapter, int start, int end) async {
    final t = text?.call(chapter);
    if (t == null) return 'a' * (end - start);
    final full = t.padRight(pagesPerChapter * glyphsPerPage, 'a');
    return full.substring(start, end);
  }

  @override
  Future<int> chapterLength(int chapter) async =>
      pagesPerChapter * glyphsPerPage;

  @override
  Future<List<OutlineItem>> outline({required String bookId}) async => [
    for (var c = 0; c < chapters; c++)
      OutlineItem(
        level: 0,
        title: 'Chapter ${c + 1}',
        target: Anchor(bookId: bookId, chapter: c, offset: 0),
      ),
  ];

  @override
  Future<List<SearchHit>> search(String query, {int maxHits = 500}) async {
    searches.add(query);
    return searchHits;
  }

  /// What [search] returns; the queries it was asked.
  List<SearchHit> searchHits = const [];
  final searches = <String>[];

  @override
  Future<CoverImage?> cover({int maxW = 600, int maxH = 900}) async => null;

  @override
  Future<void> close() async => closed = true;
}

/// Completes with a [w]×[h] solid image.
final class FakeTileHandle implements TileRequestHandle {
  FakeTileHandle(int w, int h) : image = _solid(w, h);

  var cancelled = false;

  @override
  final Future<ui.Image> image;

  @override
  void cancel() => cancelled = true;

  static Future<ui.Image> _solid(int w, int h) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..color = const ui.Color(0xFF808080),
    );
    return recorder.endRecording().toImage(w, h);
  }
}
