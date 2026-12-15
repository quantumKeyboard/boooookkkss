import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotated_page.dart';
import '../annotations/selection.dart';
import 'hit_highlight.dart';
import 'page_text_cache.dart';
import 'page_tiles.dart';
import 'reader_controller.dart';
import 'reader_screen.dart' show ReaderNavigation;
import 'reader_style.dart';

/// Paged mode: one layout page per screen, turned by swiping, tapping the edges or the keys, with a fade
/// (VISUAL_SPEC §5.5: the reader only fades). Pages without content (a blank page 0) are skipped.
class PagedReaderView extends ConsumerStatefulWidget {
  const PagedReaderView({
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
  ConsumerState<PagedReaderView> createState() => PagedReaderViewState();
}

@visibleForTesting
class PagedReaderViewState extends ConsumerState<PagedReaderView>
    with HitHighlights<PagedReaderView>
    implements ReaderNavigation {
  @override
  PageTextCache get highlightText => layout.text;
  @override
  SearchHit? get highlightHit => widget.state.highlightedHit;
  @override
  ReaderTheme get highlightTheme => widget.state.prefs.theme;
  @override
  int chapterOfPage(int page) => layout.chapterOf(page);

  int? _page;
  int _jumpSeq = -1;
  ReaderLayout? _layout;
  final _pageSizes = <int, Size>{};
  final _tables = <int, ChapterPages>{};

  ReaderLayout get layout => widget.state.layout!;

  /// The page on screen (null until the first jump is resolved).
  int? get currentPage => _page;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PagedReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final s = widget.state;
    syncHighlight(s.layout);
    if (!identical(s.layout, _layout)) {
      _layout = s.layout;
      _pageSizes.clear();
      _tables.clear();
      // Until the jump below lands, show only a page the new layout has (a smaller font → fewer pages).
      final page = _page;
      if (page != null && s.layout != null) {
        _page = math.min(page, math.max(0, s.layout!.pageCount - 1));
      }
    }
    if (s.jump.seq != _jumpSeq) {
      _jumpSeq = s.jump.seq;
      unawaited(_resolveJump(s.jump));
    }
  }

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
    final at = await l.geometry.locate(jump.anchor);
    await _prepare(at.page);
    if (!mounted || jump.seq != _jumpSeq || !identical(l, layout)) return;
    setState(() => _page = at.page);
  }

  /// Loads what drawing [page] needs: its size (fixed layout) or its chapter's table (reflowable).
  Future<void> _prepare(int page) async {
    final l = layout;
    if (l.reflowable) {
      final chapter = l.chapterOf(page);
      if (_tables.containsKey(chapter)) return;
      final table = await l.geometry.chapter(chapter);
      if (mounted && identical(l, layout)) _tables[chapter] = table;
    } else if (!_pageSizes.containsKey(page)) {
      final size = await widget.state.doc.pageSize(page);
      if (mounted && identical(l, layout)) _pageSizes[page] = size;
    }
  }

  Future<bool> _isEmpty(int page) async {
    if (!layout.reflowable) return false;
    await _prepare(page);
    final table = _tables[layout.chapterOf(page)];
    if (table == null) return false;
    final i = page - table.firstPage;
    if (i < 0 || i >= table.pages.length) return false;
    return table.pages[i].height <= 0;
  }

  @override
  void page({required bool forward}) => unawaited(_turn(forward ? 1 : -1));

  @override
  bool get canAutoScroll => false;

  @override
  void step({required bool forward}) => page(forward: forward);

  /// [_turnUnsafe], ignoring failures from a layout that was replaced meanwhile (LR_E_RANGE): the new layout
  /// acts on its own.
  Future<void> _turn(int direction) async {
    try {
      await _turnUnsafe(direction);
    } on Object {
      // stale layout
    }
  }

  Future<void> _turnUnsafe(int direction) async {
    final from = _page;
    if (from == null) return;
    final l = layout;
    var to = from + direction;
    while (to >= 0 && to < l.pageCount && await _isEmpty(to)) {
      to += direction;
    }
    if (to < 0 || to >= l.pageCount || !mounted || !identical(l, layout)) {
      return;
    }
    await _prepare(to);
    if (!mounted || _page != from) return;
    setState(() => _page = to);
    final controller = ref.read(
      readerControllerProvider(widget.bookId).notifier,
    );
    controller.hideChrome();
    final anchor = await l.geometry.anchorAt(to, 0);
    if (mounted && identical(l, layout)) controller.reportPosition(anchor);
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 100) return;
    page(forward: v < 0);
  }

  /// Only the page on screen registers for selection ([register]); the offstage neighbours do not.
  Widget _pageWidget(int page, {bool register = true}) {
    final l = layout;
    final s = widget.state;
    final theme = s.prefs.theme;
    if (l.reflowable) {
      return Align(
        alignment: Alignment.topCenter,
        child: withHighlight(
          page,
          cropTop: 0,
          scale: 1,
          _annotated(
            page,
            cropTop: 0,
            scale: 1,
            register: register,
            PageTiles(
              doc: s.doc,
              layoutKey: l.signature,
              page: page,
              pageWidthPt: l.viewport.width,
              cropTop: 0,
              cropBottom: l.viewport.height,
              scale: 1,
              background: theme.background,
              backgroundRgba: theme.engineBackgroundRgba,
            ),
          ),
        ),
      );
    }
    final size = _pageSizes[page];
    if (size == null) {
      unawaited(_prepare(page).then((_) => mounted ? setState(() {}) : null));
      return const SizedBox.expand();
    }
    final fitWidth = l.viewport.width / size.width;
    final fitPage = l.viewport.height / size.height;
    final scale = s.prefs.fit == FixedFit.page && fitPage < fitWidth
        ? fitPage
        : fitWidth;
    final tiles = PageTiles(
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
    );
    final lit = withHighlight(
      page,
      _annotated(page, tiles, cropTop: 0, scale: scale, register: register),
      cropTop: 0,
      scale: scale,
    );
    return size.height * scale > l.viewport.height
        ? SingleChildScrollView(child: Center(child: lit))
        : Center(child: lit);
  }

  /// [tiles] with the book's highlights and notes painted on them.
  Widget _annotated(
    int page,
    Widget tiles, {
    required double cropTop,
    required double scale,
    bool register = true,
  }) => AnnotatedPage(
    bookId: widget.bookId,
    page: page,
    chapter: layout.chapterOf(page),
    text: layout.text,
    cropTop: cropTop,
    scale: scale,
    theme: widget.state.prefs.theme,
    registry: register ? widget.pages : null,
    child: tiles,
  );

  @override
  Widget build(BuildContext context) {
    final current = _page;
    if (current == null) return const SizedBox.expand();
    final l = layout;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // A mouse drags to select text, it does not turn pages.
      supportedDevices: const {
        PointerDeviceKind.touch,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
        PointerDeviceKind.trackpad,
      },
      onHorizontalDragEnd: _onDragEnd,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Neighbours render offstage so their tiles are cached before the turn.
          for (final p in [current - 1, current + 1])
            if (p >= 0 && p < l.pageCount)
              Offstage(child: _pageWidget(p, register: false)),
          AnimatedSwitcher(
            duration: motionDuration(context, BkMotion.fast),
            child: KeyedSubtree(
              key: ValueKey('page-$current'),
              child: _pageWidget(current),
            ),
          ),
        ],
      ),
    );
  }
}
