import 'dart:math' as math;

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// Page index ↔ chapter tables (ADR 0009) for one document at one layout.
abstract interface class PageGeometry {
  /// The chapter's page-offset table, built once per signature (then read from the layout cache).
  Future<ChapterPages> chapter(int chapter);

  /// The page that shows [anchor] and its y in points from the top of the page's cropped content.
  Future<({int page, double y})> locate(Anchor anchor);

  /// The anchor of the first glyph at or below [y] (points from the cropped top) on [page].
  Future<Anchor> anchorAt(int page, double y);
}

/// The content box of a page: glyphs (minus separators, which have an empty box) and image blocks.
({double top, double bottom, int? firstOffset}) pageExtentOf(PageText text) {
  var top = double.infinity, bottom = double.negativeInfinity;
  int? first;
  for (final g in text.glyphs) {
    if (_isSeparator(g)) continue;
    top = math.min(top, g.box.top);
    bottom = math.max(bottom, g.box.bottom);
    first = first == null ? g.offset : math.min(first, g.offset);
  }
  for (final r in text.imageBlocks) {
    top = math.min(top, r.top);
    bottom = math.max(bottom, r.bottom);
  }
  if (top > bottom) return (top: 0, bottom: 0, firstOffset: null);
  return (top: top, bottom: bottom, firstOffset: first);
}

bool _isSeparator(Glyph g) =>
    g.box.right <= g.box.left && g.box.bottom <= g.box.top;

/// [PageGeometry] over a [BookDocument]. Reflowable chapters are measured from page text; a fixed-layout
/// page is its own chapter and is never cropped.
final class DocPageGeometry implements PageGeometry {
  DocPageGeometry({
    required this.doc,
    required this.bookId,
    required this.signature,
    required this.pageCount,
    required this.cache,
  });

  final BookDocument doc;
  final String bookId;
  final String signature;
  final int pageCount;
  final LayoutCacheRepo cache;

  bool get _reflowable => doc.info.reflowable;
  final _chapters = <int, Future<ChapterPages>>{};
  final _texts = <int, Future<PageText>>{}; // insertion-ordered: an LRU
  static const _textCacheSize = 8;

  /// Page text, with a small LRU (anchor lookups hit the same few pages).
  Future<PageText> pageText(int page) {
    final hit = _texts.remove(page);
    final text = hit ?? doc.pageText(page);
    _texts[page] = text;
    if (hit == null) {
      // A failure is not kept: a later call asks again.
      text.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_texts[page], text)) _texts.remove(page);
        },
      );
    }
    if (_texts.length > _textCacheSize) _texts.remove(_texts.keys.first);
    return text;
  }

  @override
  Future<ChapterPages> chapter(int chapter) =>
      _chapters[chapter] ??= _load(chapter).catchError((Object e) {
        _chapters.remove(chapter); // let a later call retry
        throw e;
      });

  Future<ChapterPages> _load(int chapter) async {
    if (!_reflowable) {
      final size = await doc.pageSize(chapter);
      return ChapterPages(
        chapter: chapter,
        firstPage: chapter,
        pages: [
          PageExtent(firstOffset: 0, contentTop: 0, contentBottom: size.height),
        ],
      );
    }
    final cached = await cache.get(
      bookId: bookId,
      signature: signature,
      chapter: chapter,
    );
    if (cached != null) return cached;
    final built = await _build(chapter);
    await cache.put(bookId: bookId, signature: signature, pages: built);
    return built;
  }

  Future<ChapterPages> _build(int chapter) async {
    final first = await doc.locationToPage(
      Location(chapter: chapter, pageInChapter: 0),
    );
    final end = chapter + 1 < doc.info.chapterCount
        ? await doc.locationToPage(
            Location(chapter: chapter + 1, pageInChapter: 0),
          )
        : pageCount;
    final measured = [
      for (var p = first; p < end; p++) pageExtentOf(await doc.pageText(p)),
    ];
    // A page without text starts where the next text starts (the chapter's end after its last text).
    var next = await doc.chapterLength(chapter);
    final offsets = List<int>.filled(measured.length, 0);
    for (var i = measured.length - 1; i >= 0; i--) {
      next = measured[i].firstOffset ?? next;
      offsets[i] = next;
    }
    // Text on a page may start before an empty page's "next" offset only if offsets went backwards,
    // which libreader rules out; keep them non-decreasing anyway.
    for (var i = 1; i < offsets.length; i++) {
      offsets[i] = math.max(offsets[i], offsets[i - 1]);
    }
    return ChapterPages(
      chapter: chapter,
      firstPage: first,
      pages: [
        for (var i = 0; i < measured.length; i++)
          PageExtent(
            firstOffset: offsets[i],
            contentTop: measured[i].top,
            contentBottom: measured[i].bottom,
          ),
      ],
    );
  }

  @override
  Future<({int page, double y})> locate(Anchor anchor) async {
    final table = await chapter(anchor.chapter);
    final page = table.pageForOffset(anchor.offset);
    final extent = table.pages[page - table.firstPage];
    final text = await pageText(page);
    Glyph? hit;
    for (final g in text.glyphs) {
      if (_isSeparator(g) || g.chapter != anchor.chapter) continue;
      if (g.offset >= anchor.offset && (hit == null || g.offset < hit.offset)) {
        hit = g;
      }
    }
    final y = hit == null ? 0.0 : hit.box.top - extent.contentTop;
    return (page: page, y: math.max(0.0, y));
  }

  @override
  Future<Anchor> anchorAt(int page, double y) async {
    final location = await doc.pageToLocation(page);
    final table = await chapter(location.chapter);
    final extent = table.pages[page - table.firstPage];
    final text = await pageText(page);
    final atY = extent.contentTop + y;
    Glyph? best;
    for (final g in text.glyphs) {
      if (_isSeparator(g) || g.box.bottom <= atY) continue;
      if (best == null || g.offset < best.offset) best = g;
    }
    if (best != null) {
      return Anchor(bookId: bookId, chapter: best.chapter, offset: best.offset);
    }
    // Nothing at or below y on this page: the text that comes next.
    final i = page - table.firstPage;
    final offset = i + 1 < table.pages.length
        ? table.pages[i + 1].firstOffset
        : await doc.chapterLength(location.chapter);
    return Anchor(bookId: bookId, chapter: location.chapter, offset: offset);
  }
}
