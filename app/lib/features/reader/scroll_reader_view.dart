import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotated_page.dart';
import '../annotations/selection.dart';
import 'auto_scroll.dart';
import 'auto_scroll_controller.dart';
import 'hit_highlight.dart';
import 'page_text_cache.dart';
import 'page_tiles.dart';
import 'reader_controller.dart';
import 'reader_screen.dart' show ReaderNavigation;
import 'reader_style.dart';

/// Space between fixed-layout pages, logical pixels. Reflowable pages join without a gap (ADR 0009).
const fixedPageGap = 8.0;

/// Continuous vertical scroll (the default mode): every page of the layout stacked, reflowable pages
/// cropped to their content. A centre-anchored scroll view keeps the reading point still while the
/// heights of pages above it become known.
class ScrollReaderView extends ConsumerStatefulWidget {
  const ScrollReaderView({
    super.key,
    required this.bookId,
    required this.state,
    this.pages,
  });

  final String bookId;
  final ReaderState state;

  /// Where built pages register for selection.
  final PageRegistry? pages;

  @override
  ConsumerState<ScrollReaderView> createState() => ScrollReaderViewState();
}

@visibleForTesting
class ScrollReaderViewState extends ConsumerState<ScrollReaderView>
    with HitHighlights<ScrollReaderView>, SingleTickerProviderStateMixin
    implements ReaderNavigation {
  @override
  PageTextCache get highlightText => layout.text;
  @override
  SearchHit? get highlightHit => widget.state.highlightedHit;
  @override
  ReaderTheme get highlightTheme => widget.state.prefs.theme;
  @override
  int chapterOfPage(int page) => layout.chapterOf(page);

  final _tables = <int, ChapterPages>{};
  final _loading = <int>{};
  final _pageSizes = <int, Size>{}; // fixed layout, points
  Size? _firstPageSize;

  int? _anchorPage;
  ScrollController? _scroll;
  int _jumpSeq = -1;
  ReaderLayout? _layout;
  Timer? _report;

  ReaderLayout get layout => widget.state.layout!;

  @override
  void initState() {
    super.initState();
    _sync();
    ref.listenManual(autoScrollProvider(widget.bookId), (_, next) {
      // The ticker runs only while auto-scroll does (T734).
      if (next.running && !_auto.isActive) {
        _autoLast = Duration.zero;
        _autoReported = Duration.zero;
        _auto.start();
      } else if (!next.running && _auto.isActive) {
        _auto.stop();
      }
    }, fireImmediately: true);
  }

  /// Drives auto-scroll: `jumpTo(offset + v * dt)` every frame while it runs.
  late final Ticker _auto = createTicker(_autoFrame);
  var _autoLast = Duration.zero;
  var _autoReported = Duration.zero;

  /// How often the position is reported while auto-scroll moves (the scroll debounce never fires while it does).
  static const _autoReportEvery = Duration(milliseconds: 500);

  void _autoFrame(Duration elapsed) {
    final dt =
        (elapsed - _autoLast).inMicroseconds / Duration.microsecondsPerSecond;
    _autoLast = elapsed;
    final control = ref.read(autoScrollProvider(widget.bookId).notifier);
    control.tick();
    final state = ref.read(autoScrollProvider(widget.bookId));
    final scroll = _scroll;
    if (!state.running || scroll == null || !scroll.hasClients) return;
    final speed = state.velocity(control.now);
    if (speed == 0 || dt <= 0) return;
    final prefs = widget.state.prefs;
    final reflowable = layout.reflowable;
    final px = autoScrollPixelsPerSecond(
      multiplier: speed,
      fontSizePx: reflowable ? prefs.sizePt : 20,
      lineHeight: reflowable ? prefs.lineHeight : 1.6,
    );
    final p = scroll.position;
    final target = p.pixels + px * dt;
    if (target >= p.maxScrollExtent) {
      scroll.jumpTo(p.maxScrollExtent);
      control.reachedEnd();
      unawaited(_reportTop());
      return;
    }
    scroll.jumpTo(target);
    if (elapsed - _autoReported >= _autoReportEvery) {
      _autoReported = elapsed;
      unawaited(_reportTop());
    }
  }

  @override
  void didUpdateWidget(ScrollReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFit = oldWidget.state.prefs.fit, newFit = widget.state.prefs.fit;
    if (oldFit != newFit &&
        identical(oldWidget.state.layout, widget.state.layout) &&
        !layout.reflowable &&
        _anchorPage != null) {
      // Measure the top at the old fit, then place it at the new one.
      _fitOverride = oldFit;
      final top = topOfViewport();
      final oldScale = _scaleOf(top.page);
      _fitOverride = null;
      _placeAt(top.page, top.y / oldScale * _scaleOf(top.page));
    }
    _sync();
  }

  /// Set while measuring with the previous fit.
  FixedFit? _fitOverride;

  void _sync() {
    final s = widget.state;
    syncHighlight(s.layout);
    if (!identical(s.layout, _layout)) {
      _layout = s.layout;
      _tables.clear();
      _loading.clear();
      _pageSizes.clear();
      _firstPageSize = null;
      // Until the jump below places the view, build only pages the new layout has (a smaller font → fewer).
      final anchor = _anchorPage;
      if (anchor != null && s.layout != null) {
        _anchorPage = math.min(anchor, math.max(0, s.layout!.pageCount - 1));
      }
    }
    if (s.jump.seq != _jumpSeq) {
      _jumpSeq = s.jump.seq;
      unawaited(_resolveJump(s.jump));
    }
  }

  var _placeGen = 0;

  /// [_resolveJumpUnsafe], ignoring failures from a layout that was replaced meanwhile (LR_E_RANGE): the new layout
  /// acts on its own.
  Future<void> _resolveJump(ReaderJump jump) async {
    try {
      await _resolveJumpUnsafe(jump);
    } on Object {
      // stale layout
    }
  }

  Future<void> _resolveJumpUnsafe(ReaderJump jump) async {
    final l = layout;
    if (!l.reflowable) _firstPageSize ??= await widget.state.doc.pageSize(0);
    final chapter = jump.anchor.chapter.clamp(0, l.chapterStarts.length - 1);
    await _loadChapter(chapter);
    if (chapter > 0) unawaited(_loadChapter(chapter - 1));
    if (chapter + 1 < l.chapterStarts.length) {
      unawaited(_loadChapter(chapter + 1));
    }
    final at = await l.geometry.locate(jump.anchor);
    if (!l.reflowable) await _loadPageSize(at.page);
    if (!mounted || jump.seq != _jumpSeq || !identical(l, layout)) return;
    _placeAt(at.page, at.y * _scaleOf(at.page));
  }

  /// Puts [page] at the top, scrolled [y] logical pixels into it, in a fresh scroll view (a reused
  /// position would carry the old pixel offset over).
  void _placeAt(int page, double y) {
    final old = _scroll;
    final gen = ++_placeGen;
    setState(() {
      _anchorPage = page;
      // The reader restores positions itself (anchors), not PageStorage.
      _scroll = ScrollController(
        initialScrollOffset: y,
        keepScrollOffset: false,
      )..addListener(_onScroll);
    });
    // The first layout clamps the initial offset before the pages' extents are known: set it again once
    // the list is laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old?.dispose();
      final scroll = _scroll;
      if (mounted &&
          gen == _placeGen &&
          scroll != null &&
          scroll.hasClients &&
          scroll.offset != y) {
        scroll.jumpTo(y);
      }
    });
  }

  /// Applies [change] to the page scale (zoom, fit) and keeps the same point of the page at the top.
  void _rescale(void Function() change) {
    if (_anchorPage == null) {
      change();
      return;
    }
    final top = topOfViewport();
    final yPt = top.y / _scaleOf(top.page);
    change();
    _placeAt(top.page, yPt * _scaleOf(top.page));
  }

  /// Zoom over the fit scale, fixed layout only (pinch, Ctrl+wheel). Not kept between opens.
  double get zoom => _zoom;
  var _zoom = 1.0;
  static const minZoom = 1.0, maxZoom = 4.0;

  void setZoom(double zoom) {
    final z = zoom.clamp(minZoom, maxZoom);
    if (layout.reflowable || z == _zoom) return;
    _rescale(() => _zoom = z);
  }

  // Pinch: the distance between two pointers, at the start and now.
  final _pointers = <int, Offset>{};
  double? _pinchStart;
  double _pinchZoom = 1;

  double get _pinchDistance {
    final p = _pointers.values.toList();
    return (p[0] - p[1]).distance;
  }

  void _onPointerDown(PointerDownEvent e) {
    _pointers[e.pointer] = e.position;
    if (_pointers.length == 2) {
      _pinchStart = _pinchDistance;
      _pinchZoom = _zoom;
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = e.position;
  }

  void _onPointerUp(PointerEvent e) {
    final start = _pinchStart;
    if (_pointers.length == 2 && start != null && start > 0) {
      setZoom(_pinchZoom * _pinchDistance / start);
    }
    _pointers.remove(e.pointer);
    if (_pointers.length < 2) _pinchStart = null;
  }

  void _onPointerSignal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent ||
        !HardwareKeyboard.instance.isControlPressed) {
      return;
    }
    // Not through the pointer-signal resolver: the list below registers first and would win. The list may
    // still scroll the old position, which the re-placement replaces.
    setZoom(_zoom * (e.scrollDelta.dy < 0 ? 1.25 : 0.8));
  }

  Future<void> _loadChapter(int chapter) async {
    if (_tables.containsKey(chapter) || !_loading.add(chapter)) return;
    final l = layout;
    try {
      final table = await l.geometry.chapter(chapter);
      if (mounted && identical(l, layout)) {
        setState(() => _tables[chapter] = table);
      }
    } on Object {
      // Laid out again meanwhile (LR_E_RANGE): a later build asks the new layout.
    } finally {
      _loading.remove(chapter);
    }
  }

  Future<void> _loadPageSize(int page) async {
    if (_pageSizes.containsKey(page)) return;
    final l = layout;
    final Size size;
    try {
      size = await widget.state.doc.pageSize(page);
    } on Object {
      return; // a page of an older layout
    }
    if (mounted && identical(l, layout)) {
      setState(() => _pageSizes[page] = size);
    }
  }

  /// Logical pixels per point on [page].
  double _scaleOf(int page) {
    if (layout.reflowable) return 1;
    final size = _pageSizes[page] ?? _firstPageSize;
    if (size == null || size.width == 0) return 1;
    final fitWidth = layout.viewport.width / size.width;
    final fitPage = layout.viewport.height / size.height;
    final fit =
        (_fitOverride ?? widget.state.prefs.fit) == FixedFit.page &&
            fitPage < fitWidth
        ? fitPage
        : fitWidth;
    return fit * _zoom;
  }

  /// The page's extent in the scroll view, logical pixels (an estimate until its chapter or size is known).
  double extentOf(int page) {
    final l = layout;
    if (l.reflowable) {
      final table = _tables[l.chapterOf(page)];
      final i = page - (table?.firstPage ?? 0);
      if (table == null || i < 0 || i >= table.pages.length) {
        return l.viewport.height * 0.9;
      }
      return table.pages[i].height;
    }
    final size = _pageSizes[page] ?? _firstPageSize ?? l.viewport;
    return size.height * _scaleOf(page) + fixedPageGap;
  }

  void _onScroll() {
    _report?.cancel();
    _report = Timer(const Duration(milliseconds: 150), _reportTop);
    if (widget.state.chromeVisible) {
      ref.read(readerControllerProvider(widget.bookId).notifier).hideChrome();
    }
  }

  /// The page and y (logical pixels from its top) at the top of the viewport.
  ({int page, double y}) topOfViewport() {
    final scroll = _scroll, anchor = _anchorPage;
    if (scroll == null || anchor == null || !scroll.hasClients) {
      return (page: anchor ?? 0, y: 0);
    }
    var offset = scroll.offset;
    var page = anchor;
    if (offset >= 0) {
      while (page < layout.pageCount - 1 && offset >= extentOf(page)) {
        offset -= extentOf(page);
        page++;
      }
    } else {
      while (page > 0 && offset < 0) {
        page--;
        offset += extentOf(page);
      }
      if (offset < 0) offset = 0;
    }
    return (page: page, y: offset);
  }

  Future<void> _reportTop() async {
    if (!mounted) return;
    final top = topOfViewport();
    final l = layout;
    final Anchor anchor;
    try {
      anchor = await l.geometry.anchorAt(top.page, top.y / _scaleOf(top.page));
    } on Object {
      // The book was laid out again meanwhile (the page is gone): the next scroll reports.
      return;
    }
    if (!mounted || !identical(l, layout)) return;
    ref
        .read(readerControllerProvider(widget.bookId).notifier)
        .reportPosition(anchor);
  }

  @override
  void page({required bool forward}) =>
      _scrollBy((layout.viewport.height - 48) * (forward ? 1 : -1));

  @override
  bool get canAutoScroll => true;

  @override
  void step({required bool forward}) =>
      _scrollBy(layout.viewport.height * 0.1 * (forward ? 1 : -1));

  void _scrollBy(double delta) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    final p = scroll.position;
    final to = (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (reduceMotion(context)) {
      scroll.jumpTo(to);
    } else {
      scroll.animateTo(to, duration: BkMotion.fast, curve: BkMotion.curve);
    }
  }

  @override
  void dispose() {
    _auto.dispose();
    _report?.cancel();
    _scroll?.dispose();
    super.dispose();
  }

  Widget _page(int page) {
    final l = layout;
    final s = widget.state;
    final theme = s.prefs.theme;
    final extent = extentOf(page);
    if (extent <= 0) return const SizedBox.shrink();
    if (l.reflowable) {
      final chapter = l.chapterOf(page);
      final table = _tables[chapter];
      if (table == null) {
        unawaited(_loadChapter(chapter));
        return SizedBox(height: extent);
      }
      final i = page - table.firstPage;
      if (i < 0 || i >= table.pages.length) return SizedBox(height: extent);
      final e = table.pages[i];
      final tiles = PageTiles(
        doc: s.doc,
        layoutKey: l.signature,
        page: page,
        pageWidthPt: l.viewport.width,
        cropTop: e.contentTop,
        cropBottom: e.contentBottom,
        scale: 1,
        background: theme.background,
        backgroundRgba: theme.engineBackgroundRgba,
      );
      return withHighlight(
        page,
        _annotated(page, tiles, cropTop: e.contentTop, scale: 1),
        cropTop: e.contentTop,
        scale: 1,
      );
    }
    if (!_pageSizes.containsKey(page)) unawaited(_loadPageSize(page));
    final size = _pageSizes[page] ?? _firstPageSize ?? l.viewport;
    final scale = _scaleOf(page);
    return Padding(
      padding: const EdgeInsets.only(bottom: fixedPageGap),
      child: Center(
        child: withHighlight(
          page,
          _annotated(
            page,
            cropTop: 0,
            scale: scale,
            PageTiles(
              doc: s.doc,
              layoutKey: '${l.signature}:${theme.id}',
              page: page,
              pageWidthPt: size.width,
              cropTop: 0,
              cropBottom: size.height,
              scale: scale,
              background: theme.background,
              backgroundRgba: theme.engineBackgroundRgba,
              invertText: theme.isDark,
            ),
          ),
          cropTop: 0,
          scale: scale,
        ),
      ),
    );
  }

  /// [tiles] with the book's highlights and notes painted on them.
  Widget _annotated(
    int page,
    Widget tiles, {
    required double cropTop,
    required double scale,
  }) => AnnotatedPage(
    bookId: widget.bookId,
    page: page,
    chapter: layout.chapterOf(page),
    text: layout.text,
    cropTop: cropTop,
    scale: scale,
    theme: widget.state.prefs.theme,
    registry: widget.pages,
    child: tiles,
  );

  @override
  Widget build(BuildContext context) {
    final anchor = _anchorPage, scroll = _scroll;
    if (anchor == null || scroll == null) return const SizedBox.expand();
    final centerKey = ValueKey('center-$_placeGen');
    final list = CustomScrollView(
      // A new scroll position per placement: a reused one would carry the old pixel offset over.
      key: ValueKey('scroll-$_placeGen'),
      controller: scroll,
      center: centerKey,
      // Prefetch about one viewport each way.
      scrollCacheExtent: const ScrollCacheExtent.viewport(1),
      slivers: [
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, i) => _page(anchor - 1 - i),
            childCount: anchor,
          ),
        ),
        SliverList(
          key: centerKey,
          delegate: SliverChildBuilderDelegate(
            (context, i) => _page(anchor + i),
            childCount: layout.pageCount - anchor,
          ),
        ),
      ],
    );
    if (layout.reflowable) return list;
    final width = layout.viewport.width * _zoom;
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerUp,
      onPointerSignal: _onPointerSignal,
      child: _zoom == 1
          ? list
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: width, child: list),
            ),
    );
  }
}

/// Paints the reader background behind the pages.
class ReaderBackground extends StatelessWidget {
  const ReaderBackground({super.key, required this.theme, required this.child});

  final ReaderTheme theme;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: theme.background, child: child);
}
