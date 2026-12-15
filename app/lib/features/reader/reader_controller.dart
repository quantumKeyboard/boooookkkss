import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Size;

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'page_geometry.dart';
import 'page_text_cache.dart';
import 'reader_providers.dart';
import 'reader_screen.dart';
import 'reader_style.dart';
import 'supported_formats.dart';

/// The document laid out for one viewport and one set of prefs.
final class ReaderLayout {
  const ReaderLayout({
    required this.viewport,
    required this.signature,
    required this.pageCount,
    required this.chapterStarts,
    required this.geometry,
    required this.reflowable,
    required this.text,
  });

  /// Logical pixels. Reflowable pages are laid out at this size, 1 pt = 1 dp.
  final Size viewport;
  final String signature;
  final int pageCount;

  /// First page of each chapter (fixed layout: every page).
  final List<int> chapterStarts;
  final PageGeometry geometry;
  final bool reflowable;

  /// Page text of this layout, shared by search hits, highlights and selection.
  final PageTextCache text;

  /// The chapter that holds [page].
  int chapterOf(int page) {
    var lo = 0, hi = chapterStarts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (chapterStarts[mid] <= page) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }
}

/// Where the reader should put the view: [anchor] at the top of the viewport. [seq] changes on every jump
/// (open, go-to, relayout), so views re-anchor even when the anchor is the same.
typedef ReaderJump = ({Anchor anchor, int seq});

final class ReaderState {
  const ReaderState({
    required this.book,
    required this.doc,
    required this.prefs,
    required this.position,
    required this.jump,
    this.layout,
    this.chromeVisible = false,
    this.highlightedHit,
    this.trailDepth = 0,
  });

  final Book book;
  final BookDocument doc;
  final ReaderPrefs prefs;

  /// The anchor at the top of the screen (reported by the views).
  final Anchor position;
  final ReaderJump jump;

  /// Null until the view has reported its size.
  final ReaderLayout? layout;
  final bool chromeVisible;
  final SearchHit? highlightedHit;

  /// How many places the reader can jump back to (T718): the positions left by jumps (contents, search, go-to, notes).
  final int trailDepth;

  DocInfo get info => doc.info;

  ReaderState copyWith({
    ReaderPrefs? prefs,
    Anchor? position,
    ReaderJump? jump,
    ReaderLayout? layout,
    bool? chromeVisible,
    SearchHit? highlightedHit,
    bool clearHit = false,
    int? trailDepth,
  }) => ReaderState(
    book: book,
    doc: doc,
    prefs: prefs ?? this.prefs,
    position: position ?? this.position,
    jump: jump ?? this.jump,
    layout: layout ?? this.layout,
    chromeVisible: chromeVisible ?? this.chromeVisible,
    highlightedHit: clearHit ? null : (highlightedHit ?? this.highlightedHit),
    trailDepth: trailDepth ?? this.trailDepth,
  );
}

/// The layout signature (DESIGN §8.3) of [prefs] at [viewport].
String readerSignature(ReaderPrefs prefs, Size viewport) => layoutSignature(
  fontFamily: prefs.fontId,
  fontSize: prefs.sizePt,
  width: viewport.width,
  height: viewport.height,
  lineSpacing: prefs.lineHeight,
  margins: prefs.marginAt(viewport.width),
  themeCss: prefs.userCssAt(viewport.width),
);

/// Where the next open of a book starts instead of its saved position (a highlight picked on the book detail
/// screen). Read once and cleared by the controller. Not auto-disposed: it is set before the reader exists.
final readerStartProvider =
    NotifierProvider.family<ReaderStart, Anchor?, String>(ReaderStart.new);

class ReaderStart extends Notifier<Anchor?> {
  ReaderStart(this.bookId);

  final String bookId;

  @override
  Anchor? build() => null;

  void set(Anchor? at) => state = at;
}

final readerControllerProvider = AsyncNotifierProvider.autoDispose
    .family<ReaderController, ReaderState, String>(ReaderController.new);

/// Opens a book, lays it out for the viewport and tracks the position as an [Anchor].
class ReaderController extends AsyncNotifier<ReaderState> {
  ReaderController(this.bookId);

  final String bookId;
  var _seq = 0;
  var _layoutGen = 0;

  @override
  Future<ReaderState> build() async {
    final opened = await ref.watch(openedBookProvider(bookId).future);
    refuseUnsupported(opened.doc.info);
    final db = await ref.watch(appDatabaseProvider.future);
    _db = db;
    final prefs = await _loadPrefs(db.settings);
    final saved = await db.progress.get(bookId);
    _saved = saved?.anchor;
    final override = ref.read(readerStartProvider(bookId));
    if (override != null) {
      ref.read(readerStartProvider(bookId).notifier).set(null);
    }
    _position = override ?? saved?.anchor;
    _lifecycle = AppLifecycleListener(
      onPause: () => unawaited(flushPosition()),
      onHide: () => unawaited(flushPosition()),
    );
    ref.onDispose(() {
      _lifecycle?.dispose();
      unawaited(flushPosition()); // closing the reader
    });
    final start = _position ?? Anchor(bookId: bookId, chapter: 0, offset: 0);
    return ReaderState(
      book: opened.book,
      doc: opened.doc,
      prefs: prefs,
      position: start,
      jump: (anchor: start, seq: _seq),
    );
  }

  Future<ReaderPrefs> _loadPrefs(SettingsRepo settings) async {
    final json =
        await settings.get(SettingsKeys.readerBook(bookId)) ??
        await settings.get(SettingsKeys.readerDefaults);
    if (json == null) return ReaderPrefs.defaults;
    try {
      return ReaderPrefs.fromJson(jsonDecode(json) as Map<String, Object?>);
    } on FormatException {
      return ReaderPrefs.defaults;
    }
  }

  ReaderState? get _current => state.value;

  /// The view's size changed (or is known for the first time): lay out again and keep the position.
  Future<void> setViewport(Size viewport) async {
    final s = _current;
    if (s == null || s.layout?.viewport == viewport) return;
    await _relayout(viewport, s.prefs);
  }

  Future<void> _relayout(Size viewport, ReaderPrefs prefs) async {
    final s = _current!;
    final gen = ++_layoutGen;
    final db = await ref.read(appDatabaseProvider.future);
    final doc = s.doc;
    final info = doc.info;
    final ReaderLayout layout;
    if (info.reflowable) {
      final signature = readerSignature(prefs, viewport);
      final pages = await doc.layout(
        LayoutParams(
          pageWidthPt: viewport.width,
          pageHeightPt: viewport.height,
          fontSizePt: prefs.sizePt,
          userCss: prefs.userCssAt(viewport.width),
        ),
      );
      // Queued together (the helper runs them in order), not one round trip at a time.
      final starts = await Future.wait([
        for (var c = 0; c < doc.info.chapterCount; c++)
          doc.locationToPage(Location(chapter: c, pageInChapter: 0)),
      ]);
      layout = ReaderLayout(
        viewport: viewport,
        signature: signature,
        pageCount: pages,
        chapterStarts: starts,
        reflowable: true,
        text: PageTextCache(doc),
        geometry: DocPageGeometry(
          doc: doc,
          bookId: bookId,
          signature: signature,
          pageCount: pages,
          cache: db.layoutCache,
        ),
      );
      unawaited(db.layoutCache.prune(bookId: bookId));
    } else {
      final key = 'fixed:${s.book.partialHash}';
      layout = ReaderLayout(
        viewport: viewport,
        signature: key,
        pageCount: info.pageCount,
        chapterStarts: [for (var p = 0; p < info.pageCount; p++) p],
        reflowable: false,
        text: PageTextCache(doc),
        geometry: DocPageGeometry(
          doc: doc,
          bookId: bookId,
          signature: key,
          pageCount: info.pageCount,
          cache: db.layoutCache,
        ),
      );
    }
    if (gen != _layoutGen) return; // a newer layout started meanwhile
    final now = _current!;
    _layout = layout;
    state = AsyncData(
      now.copyWith(
        prefs: prefs,
        layout: layout,
        jump: (anchor: now.position, seq: ++_seq),
      ),
    );
  }

  /// The positions jumps left behind, newest last (T718). Anchors are layout-independent, so a relayout keeps them.
  final List<Anchor> _trail = [];

  /// A jump closer than this (same chapter) is a hop, not worth a way back: about two standard pages.
  static const trailMinChars = 3000;

  /// The most positions remembered.
  static const trailLimit = 20;

  /// Whether [goBack] has somewhere to go.
  bool get canGoBack => _trail.isNotEmpty;

  /// Puts [anchor] at the top of the screen and remembers where the reader was when the jump is a long one (another
  /// chapter or page, or more than [trailMinChars] characters away).
  void goTo(Anchor anchor, {SearchHit? highlight}) {
    final s = _current;
    if (s == null) return;
    final from = s.position;
    if (from != anchor &&
        (from.chapter != anchor.chapter ||
            (from.offset - anchor.offset).abs() > trailMinChars) &&
        (_trail.isEmpty || _trail.last != from)) {
      _trail.add(from);
      if (_trail.length > trailLimit) _trail.removeAt(0);
    }
    _jump(s, anchor, highlight: highlight);
  }

  /// Returns to where the last jump came from.
  void goBack() {
    final s = _current;
    if (s == null || _trail.isEmpty) return;
    _jump(s, _trail.removeLast());
  }

  void _jump(ReaderState s, Anchor anchor, {SearchHit? highlight}) {
    _position = anchor;
    state = AsyncData(
      s.copyWith(
        position: anchor,
        jump: (anchor: anchor, seq: ++_seq),
        highlightedHit: highlight,
        clearHit: highlight == null,
        trailDepth: _trail.length,
      ),
    );
  }

  /// The views report the anchor at the top of the screen.
  void reportPosition(Anchor top) {
    final s = _current;
    if (s == null || s.position == top) return;
    state = AsyncData(s.copyWith(position: top));
    _position = top;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, () => unawaited(flushPosition()));
  }

  /// How long the position must stay still before it is saved.
  static const saveDelay = Duration(seconds: 1);
  Timer? _saveTimer;
  Anchor? _saved;

  // The latest position and layout, readable while the provider is being disposed.
  Anchor? _position;
  ReaderLayout? _layout;
  AppDatabase? _db;
  AppLifecycleListener? _lifecycle;

  /// Saves the current position now (pause, close, and 1 s after scrolling stops).
  Future<void> flushPosition() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    final anchor = _position, db = _db;
    if (anchor == null || db == null || anchor == _saved) return;
    _saved = anchor;
    await db.progress.save(
      BookProgress(
        anchor: anchor,
        percent: await _percentOf(_layout, anchor),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  Future<double> _percentOf(ReaderLayout? l, Anchor anchor) async {
    if (l == null || l.pageCount <= 1) return 0;
    try {
      final page = (await l.geometry.chapter(anchor.chapter))
          .pageForOffset(anchor.offset);
      return (page / (l.pageCount - 1)).clamp(0.0, 1.0);
    } on Object {
      return 0;
    }
  }

  /// Applies new reader settings: relays out when they change the layout (keeping the anchor at the top)
  /// and saves them for this book and as the default for books not opened yet.
  Future<void> setPrefs(ReaderPrefs prefs) async {
    final s = _current;
    if (s == null || s.prefs == prefs) return;
    final db = _db!;
    final json = jsonEncode(prefs.toJson());
    unawaited(db.settings.put(SettingsKeys.readerBook(bookId), json));
    unawaited(db.settings.put(SettingsKeys.readerDefaults, json));
    final l = s.layout;
    final relayout =
        l != null &&
        s.info.reflowable &&
        readerSignature(prefs, l.viewport) != l.signature;
    // A new reading view starts from the current position.
    final modeChanged = prefs.mode != s.prefs.mode;
    state = AsyncData(
      s.copyWith(
        prefs: prefs,
        jump: modeChanged ? (anchor: s.position, seq: ++_seq) : null,
      ),
    );
    if (relayout) await _relayout(l.viewport, prefs);
  }

  /// Every match of [query] in the book (a full text extraction, off the UI isolate).
  Future<List<SearchHit>> search(String query) async {
    final s = _current;
    if (s == null || query.trim().isEmpty) return const [];
    return s.doc.search(query);
  }

  /// Puts [hit] at the top and highlights it.
  void goToHit(SearchHit hit) => goTo(
    Anchor(bookId: bookId, chapter: hit.chapter, offset: hit.start),
    highlight: hit,
  );

  /// Puts the first text of layout [page] (clamped) at the top.
  Future<void> goToPage(int page) async {
    final l = _current?.layout;
    if (l == null) return;
    final p = page.clamp(0, l.pageCount - 1);
    final anchor = await l.geometry.anchorAt(p, 0);
    goTo(anchor);
  }

  /// Goes to [percent] (0–1) of the book's pages in the current layout.
  Future<void> goToPercent(double percent) async {
    final l = _current?.layout;
    if (l == null) return;
    await goToPage((percent.clamp(0.0, 1.0) * (l.pageCount - 1)).round());
  }

  /// How far [position] is into the book, 0–1, by layout page.
  Future<double> percentOf(Anchor position) => _percentOf(_layout, position);

  Future<List<OutlineItem>>? _outline;

  /// The book's table of contents, read once per open (off the UI isolate).
  Future<List<OutlineItem>> outline() {
    final s = _current;
    if (s == null) return Future.value(const []);
    return _outline ??= s.doc.outline(bookId: bookId);
  }

  void toggleChrome() {
    final s = _current;
    if (s == null) return;
    state = AsyncData(s.copyWith(chromeVisible: !s.chromeVisible));
  }

  void hideChrome() {
    final s = _current;
    if (s == null || !s.chromeVisible) return;
    state = AsyncData(s.copyWith(chromeVisible: false));
  }
}
