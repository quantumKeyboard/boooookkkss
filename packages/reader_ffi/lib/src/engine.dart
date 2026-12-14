import 'dart:async';
import 'dart:ffi' show NativeApi;
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:domain/domain.dart';

import 'cover.dart';
import 'helper_isolate.dart';
import 'native_library.dart';
import 'native_ops.dart';
import 'root_ffi.dart';
import 'tiles.dart';

/// The book engine: one per app. Owns the helper isolate that makes every blocking libreader call.
abstract interface class ReaderEngine {
  /// Loads libreader and starts its render workers. [workerThreads] and [storeLimitBytes] of 0 pick
  /// libreader's defaults. Throws `ReaderException` for bad arguments.
  ///
  /// libreader is process-wide: while another engine is live, a new one shares it and its
  /// [workerThreads]/[storeLimitBytes] are ignored. libreader shuts down when the last engine is disposed.
  static Future<ReaderEngine> start({
    int workerThreads = 0,
    int storeLimitBytes = 0,
  }) => _NativeReaderEngine.start(workerThreads, storeLimitBytes);

  /// Opens a book. Throws `ReaderException` (`open`, `password`, …); throws [StateError] synchronously
  /// once [dispose] has been called.
  Future<BookDocument> open(String path);

  /// Makes a font file available to reflowable layout under the CSS family name [family] (matched
  /// case-insensitively). Registering the same family, [bold] and [italic] again replaces the font.
  /// Fonts are cached per document, so a document picks up a newly registered family when it is next
  /// opened. Throws `ReaderException` (`open` for an unreadable file or not a font, `argument` for an
  /// empty family); throws [StateError] synchronously once [dispose] has been called.
  Future<void> registerFont({
    required String family,
    required String path,
    bool bold = false,
    bool italic = false,
  });

  /// Closes this engine's open documents and stops its helper; the last live engine also shuts
  /// libreader down. Idempotent.
  Future<void> dispose();
}

/// An open book. After [close] (or the engine's dispose) every method except [info] and [close]
/// throws [StateError] synchronously.
abstract interface class BookDocument {
  /// Format, chapter and page counts for the current layout, metadata. Updated by [layout]. Still
  /// readable after [close] (it is a cached value, not a native call).
  DocInfo get info;

  /// Lays a reflowable document out (no-op for fixed ones); returns the page count.
  Future<int> layout(LayoutParams p);

  Future<Location> pageToLocation(int page);

  Future<int> locationToPage(Location loc);

  /// Page size in points.
  Future<Size> pageSize(int page);

  /// Queues an async render of one tile; never blocks. The tile shows the layout from the latest
  /// [layout] call made before it: for a reflowable document, tiles still in flight when [layout] is
  /// called are cancelled, and tiles requested while a layout runs wait for it. [close] cancels the
  /// document's tiles.
  TileRequestHandle renderTile(TileRequest r);

  /// The text of [page] in the current layout: one [Glyph] per UTF-16 code unit of its chapter's text
  /// that falls on the page, in order, plus the page's image blocks (page points).
  ///
  /// A glyph's `chapter` and `offset` index the chapter text (see [chapterTextRange]) and do not depend
  /// on the layout. The glyphs of a chapter's pages, in page order, spell its text exactly, with offsets
  /// 0, 1, 2, …: drawn characters have their box, and the separators between them (`' '`, `'\n'`) an
  /// empty box at the left edge of the character that follows. Whitespace and soft hyphens as drawn are
  /// not text: separators come from the book, not from where lines happen to break. For fixed-layout
  /// documents the chapter is the page.
  Future<PageText> pageText(int page);

  /// UTF-16 code units `[start, end)` of [chapter]'s text. Throws `ReaderException(range)` unless
  /// `0 <= start <= end <= chapterLength(chapter)`. A bound that splits a surrogate pair yields U+FFFD
  /// for the cut half (the text crosses FFI as UTF-8).
  Future<String> chapterTextRange(int chapter, int start, int end);

  /// Length of [chapter]'s text in UTF-16 code units (the same in every layout).
  Future<int> chapterLength(int chapter);

  /// The table of contents, in reading order of the outline tree; levels start at 0. Each target is
  /// a chapter-text position (see [chapterTextRange]), so it does not depend on the layout. The
  /// document does not know its library identity, so the caller passes [bookId] (`books.id`) for the
  /// targets' [Anchor]s. An entry without a target borrows its first descendant's; entries with none
  /// are dropped. Empty when the book has no outline. Runs on the helper isolate.
  Future<List<OutlineItem>> outline({required String bookId});

  /// Up to [maxHits] matches of [query] in the chapter texts, in book order, as UTF-16 ranges of
  /// chapter text (see [chapterTextRange]); they do not depend on the layout. Case-insensitive (simple
  /// lower-casing); a whitespace run in [query] matches one separator (`' '` or `'\n'`), so a phrase is
  /// found across line and paragraph breaks; soft hyphens and leading/trailing whitespace in [query]
  /// are ignored. Matches do not overlap or span chapters (for fixed-layout documents a chapter is
  /// a page, so a phrase broken across pages is not found). An empty query finds nothing. Throws
  /// `ReaderException(argument)` for [maxHits] < 1.
  ///
  /// Scans the whole book (a full text extraction) on the helper isolate, so other calls on this
  /// engine's helper wait for it.
  Future<List<SearchHit>> search(String query, {int maxHits = 500});

  /// The first page of the current layout that is not blank (looking at most 4 pages in; else page
  /// 0), fitted into [maxW] × [maxH] pixels, over white. Null when libreader cannot make one (no page,
  /// or the page fails to render); throws `ReaderException(argument)` for a box outside 1..8192.
  Future<CoverImage?> cover({int maxW = 600, int maxH = 900});

  /// Releases the document once calls queued before it have finished. Idempotent.
  Future<void> close();
}

final class _NativeReaderEngine implements ReaderEngine {
  _NativeReaderEngine(this._helper);

  final HelperIsolate _helper;
  final _tiles = TileRouter();
  final _docs = <_NativeBookDocument>{};
  final _opening = <Future<void>>{};
  Future<void>? _disposed;

  // lr_init/lr_shutdown are process-wide. Live engines are counted, and init/shutdown steps run one at a
  // time in call order (each engine's helper is a different thread, so they could otherwise interleave).
  static var _live = 0;
  static Future<void> _lifecycle = Future.value();

  static Future<T> _serially<T>(Future<T> Function() step) {
    final result = _lifecycle.then((_) => step());
    _lifecycle = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  static Future<ReaderEngine> start(
    int workerThreads,
    int storeLimitBytes,
  ) async {
    final path = debugLibreaderPath;
    configureRootFfi(path);
    final apiDlData = NativeApi.initializeApiDLData.address;
    final helper = await HelperIsolate.spawn(path);
    try {
      await _serially(() async {
        await _init(helper, apiDlData, workerThreads, storeLimitBytes);
        _live++;
      });
    } catch (_) {
      await helper.stop();
      rethrow;
    }
    // After the helper has loaded libreader, so opening it here is only a reference-count bump.
    warmUpRootFfi();
    return _NativeReaderEngine(helper);
  }

  @override
  Future<BookDocument> open(String path) {
    _checkLive();
    final opening = _openDoc(path);
    final settled = opening.then<void>((_) {}, onError: (Object _) {});
    _opening.add(settled);
    return opening.whenComplete(() => _opening.remove(settled));
  }

  @override
  Future<void> registerFont({
    required String family,
    required String path,
    bool bold = false,
    bool italic = false,
  }) {
    _checkLive();
    return _helper.run(() => nativeRegisterFont(family, path, bold, italic));
  }

  Future<BookDocument> _openDoc(String path) async {
    final (address, info) = await _open(_helper, path);
    final doc = _NativeBookDocument(this, address, info);
    _docs.add(doc); // even if dispose() started meanwhile: it waits for opens, then closes every doc
    if (_disposed != null) throw StateError('ReaderEngine was disposed');
    return doc;
  }

  @override
  Future<void> dispose() => _disposed ??= _dispose();

  Future<void> _dispose() async {
    try {
      await Future.wait(_opening.toList()); // settled futures: never fail
      await Future.wait([for (final d in _docs.toList()) d.close()]);
    } finally {
      // Even if a close failed: close() cancels the document's tiles before it can fail.
      await _tiles.close();
      try {
        await _serially(() async {
          if (--_live == 0) await _shutdown(_helper);
        });
      } finally {
        await _helper.stop();
      }
    }
  }

  void _checkLive() {
    if (_disposed != null) throw StateError('ReaderEngine was disposed');
  }
}

final class _NativeBookDocument implements BookDocument {
  _NativeBookDocument(this._engine, this._address, this._info);

  final _NativeReaderEngine _engine;
  final int _address;
  DocInfo _info;
  Future<void>? _closed;
  final _tiles = <Tile>{}; // not yet completed
  Future<void>? _layingOut; // the latest layout, settled (never fails)

  HelperIsolate get _helper => _engine._helper;

  @override
  DocInfo get info => _info;

  @override
  Future<int> layout(LayoutParams p) {
    _checkOpen();
    final run = _layout(_helper, _address, p);
    // A fixed-layout document ignores layout: its tiles stay valid.
    if (!_info.reflowable) return _adopt(run);
    _cancelTiles(); // they were requested for the old layout
    final settled = run.then<void>((_) {}, onError: (Object _) {});
    _layingOut = settled;
    return _adopt(run).whenComplete(() {
      if (identical(_layingOut, settled)) _layingOut = null;
    });
  }

  Future<int> _adopt(Future<(int, DocInfo)> run) async {
    final (count, info) = await run;
    _info = info;
    return count;
  }

  @override
  TileRequestHandle renderTile(TileRequest r) {
    _checkOpen();
    final router = _engine._tiles;
    final tile = Tile(r, router, _tiles.remove);
    _tiles.add(tile);
    final layingOut = _layingOut;
    if (layingOut == null) {
      router.submit(tile, _address);
    } else {
      // Rendering now would race the layout on the worker threads; a cancel meanwhile settles the tile.
      layingOut.then((_) => router.submit(tile, _address));
    }
    return tile;
  }

  @override
  Future<CoverImage?> cover({int maxW = 600, int maxH = 900}) {
    _checkOpen();
    return _cover(_helper, _address, maxW, maxH).then(
      (c) => c == null
          ? null
          : CoverImage(width: c.$1, height: c.$2, pixels: c.$3),
    );
  }

  void _cancelTiles() {
    for (final t in _tiles.toList()) {
      t.cancel();
    }
  }

  @override
  Future<Location> pageToLocation(int page) {
    _checkOpen();
    return _pageToLocation(
      _helper,
      _address,
      page,
    ).then((l) => Location(chapter: l.$1, pageInChapter: l.$2));
  }

  @override
  Future<int> locationToPage(Location loc) {
    _checkOpen();
    return _locationToPage(_helper, _address, loc.chapter, loc.pageInChapter);
  }

  @override
  Future<Size> pageSize(int page) {
    _checkOpen();
    return _pageSize(_helper, _address, page).then((s) => Size(s.$1, s.$2));
  }

  @override
  Future<PageText> pageText(int page) {
    _checkOpen();
    return _pageText(_helper, _address, page);
  }

  @override
  Future<String> chapterTextRange(int chapter, int start, int end) {
    _checkOpen();
    return _chapterTextRange(_helper, _address, chapter, start, end);
  }

  @override
  Future<int> chapterLength(int chapter) {
    _checkOpen();
    return _chapterLength(_helper, _address, chapter);
  }

  @override
  Future<List<SearchHit>> search(String query, {int maxHits = 500}) {
    _checkOpen();
    return _search(_helper, _address, query, maxHits);
  }

  @override
  Future<List<OutlineItem>> outline({required String bookId}) {
    _checkOpen();
    return _outline(_helper, _address).then(
      (raw) => [
        for (final e in raw)
          OutlineItem(
            level: e.level,
            title: e.title,
            target: Anchor(
              bookId: bookId,
              chapter: e.chapter,
              offset: e.offset,
            ),
          ),
      ],
    );
  }

  @override
  Future<void> close() {
    final closed = _closed;
    if (closed != null) return closed;
    _engine._docs.remove(this);
    _cancelTiles();
    return _closed = _close(_helper, _address);
  }

  void _checkOpen() {
    if (_closed != null) throw StateError('BookDocument is closed');
  }
}

// Helper tasks are built in top-level functions so each closure captures only sendable values.
Future<void> _init(HelperIsolate h, int api, int workers, int store) =>
    h.run(() => nativeInit(api, workers, store));
Future<void> _shutdown(HelperIsolate h) => h.run(nativeShutdown);
Future<(int, DocInfo)> _open(HelperIsolate h, String path) =>
    h.run(() => nativeOpen(path));
Future<void> _close(HelperIsolate h, int doc) => h.run(() => nativeClose(doc));
Future<(int, DocInfo)> _layout(HelperIsolate h, int doc, LayoutParams p) {
  final (w, ht, font, css) = (
    p.pageWidthPt,
    p.pageHeightPt,
    p.fontSizePt,
    p.userCss,
  );
  return h.run(() => nativeLayout(doc, w, ht, font, css));
}

Future<(int, int)> _pageToLocation(HelperIsolate h, int doc, int page) =>
    h.run(() => nativePageToLocation(doc, page));
Future<int> _locationToPage(HelperIsolate h, int doc, int ch, int page) =>
    h.run(() => nativeLocationToPage(doc, ch, page));
Future<(int, int, Uint8List)?> _cover(
  HelperIsolate h,
  int doc,
  int w,
  int ht,
) => h.run(() => nativeCover(doc, w, ht));
Future<(double, double)> _pageSize(HelperIsolate h, int doc, int page) =>
    h.run(() => nativePageSize(doc, page));
Future<PageText> _pageText(HelperIsolate h, int doc, int page) =>
    h.run(() => nativePageText(doc, page));
Future<int> _chapterLength(HelperIsolate h, int doc, int chapter) =>
    h.run(() => nativeChapterLength(doc, chapter));
Future<String> _chapterTextRange(
  HelperIsolate h,
  int doc,
  int chapter,
  int start,
  int end,
) => h.run(() => nativeChapterTextRange(doc, chapter, start, end));
Future<List<SearchHit>> _search(
  HelperIsolate h,
  int doc,
  String query,
  int maxHits,
) => h.run(() => nativeSearch(doc, query, maxHits));
Future<List<RawOutlineEntry>> _outline(HelperIsolate h, int doc) =>
    h.run(() => nativeOutline(doc));
