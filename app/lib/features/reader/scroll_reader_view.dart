import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  });

  final String bookId;
  final ReaderState state;

  @override
  ConsumerState<ScrollReaderView> createState() => ScrollReaderViewState();
}

@visibleForTesting
class ScrollReaderViewState extends ConsumerState<ScrollReaderView>
    implements ReaderNavigation {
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
  }

  @override
  void didUpdateWidget(ScrollReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final s = widget.state;
    if (!identical(s.layout, _layout)) {
      _layout = s.layout;
      _tables.clear();
      _loading.clear();
      _pageSizes.clear();
      _firstPageSize = null;
    }
    if (s.jump.seq != _jumpSeq) {
      _jumpSeq = s.jump.seq;
      unawaited(_resolveJump(s.jump));
    }
  }

  Future<void> _resolveJump(ReaderJump jump) async {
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
    final old = _scroll;
    setState(() {
      _anchorPage = at.page;
      // The reader restores positions itself (anchors), not PageStorage.
      _scroll = ScrollController(
        initialScrollOffset: at.y * _scaleOf(at.page),
        keepScrollOffset: false,
      )..addListener(_onScroll);
    });
    // The first layout clamps the initial offset before the pages' extents are known: set it again once
    // the list is laid out.
    final y = at.y * _scaleOf(at.page);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old?.dispose();
      final scroll = _scroll;
      if (mounted &&
          jump.seq == _jumpSeq &&
          scroll != null &&
          scroll.hasClients &&
          scroll.offset != y) {
        scroll.jumpTo(y);
      }
    });
  }

  Future<void> _loadChapter(int chapter) async {
    if (_tables.containsKey(chapter) || !_loading.add(chapter)) return;
    final l = layout;
    try {
      final table = await l.geometry.chapter(chapter);
      if (mounted && identical(l, layout)) {
        setState(() => _tables[chapter] = table);
      }
    } finally {
      _loading.remove(chapter);
    }
  }

  Future<void> _loadPageSize(int page) async {
    if (_pageSizes.containsKey(page)) return;
    final l = layout;
    final size = await widget.state.doc.pageSize(page);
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
    if (widget.state.prefs.fit == FixedFit.width) return fitWidth;
    final fitPage = layout.viewport.height / size.height;
    return fitPage < fitWidth ? fitPage : fitWidth;
  }

  /// The page's extent in the scroll view, logical pixels (an estimate until its chapter or size is known).
  double extentOf(int page) {
    final l = layout;
    if (l.reflowable) {
      final table = _tables[l.chapterOf(page)];
      if (table == null) return l.viewport.height * 0.9;
      return table.pages[page - table.firstPage].height;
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
    final anchor = await l.geometry.anchorAt(
      top.page,
      top.y / _scaleOf(top.page),
    );
    if (!mounted || !identical(l, layout)) return;
    ref
        .read(readerControllerProvider(widget.bookId).notifier)
        .reportPosition(anchor);
  }

  @override
  void page({required bool forward}) =>
      _scrollBy((layout.viewport.height - 48) * (forward ? 1 : -1));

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
      final e = table.pages[page - table.firstPage];
      return PageTiles(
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
    }
    if (!_pageSizes.containsKey(page)) unawaited(_loadPageSize(page));
    final size = _pageSizes[page] ?? _firstPageSize ?? l.viewport;
    final scale = _scaleOf(page);
    return Padding(
      padding: const EdgeInsets.only(bottom: fixedPageGap),
      child: Center(
        child: PageTiles(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final anchor = _anchorPage, scroll = _scroll;
    if (anchor == null || scroll == null) return const SizedBox.expand();
    final centerKey = ValueKey('center-$_jumpSeq');
    return CustomScrollView(
      // A new scroll position per jump: a reused one would carry the old pixel offset over.
      key: ValueKey('scroll-$_jumpSeq'),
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
