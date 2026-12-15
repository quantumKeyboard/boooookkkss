import 'dart:async';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' as d;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../dictionary/underline_painter.dart';
import '../dictionary/vocab_providers.dart';
import '../dictionary/vocab_underlines.dart';
import '../reader/page_text_cache.dart';
import 'annotation_providers.dart';
import 'annotation_verifier.dart';
import 'line_rects.dart';
import 'selection.dart';

/// The boxes (page points) of the glyphs of [page] that lie in [start, end).
List<ui.Rect> glyphBoxesIn(d.PageText text, d.Anchor start, d.Anchor end) {
  bool inside(d.Glyph g) {
    final afterStart =
        g.chapter > start.chapter ||
        (g.chapter == start.chapter && g.offset >= start.offset);
    final beforeEnd =
        g.chapter < end.chapter ||
        (g.chapter == end.chapter && g.offset < end.offset);
    return afterStart && beforeEnd;
  }

  return [
    for (final g in text.glyphs)
      if (inside(g))
        ui.Rect.fromLTRB(g.box.left, g.box.top, g.box.right, g.box.bottom),
  ];
}

/// One painted range: line rectangles in page points, a fill, and whether a note marker follows it.
@immutable
final class PaintedRange {
  const PaintedRange({
    required this.id,
    required this.rects,
    required this.fill,
    this.marker,
  });

  final String id;
  final List<ui.Rect> rects;
  final Color fill;

  /// A note: the marker's colour, drawn after the last rectangle.
  final Color? marker;

  @override
  bool operator ==(Object other) =>
      other is PaintedRange &&
      other.id == id &&
      other.fill == fill &&
      other.marker == marker &&
      _listEquals(other.rects, rects);

  @override
  int get hashCode => Object.hash(id, fill, marker, Object.hashAll(rects));
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// A page's tiles with the book's highlights and notes painted over them.
class AnnotatedPage extends ConsumerStatefulWidget {
  const AnnotatedPage({
    super.key,
    required this.bookId,
    required this.page,
    required this.chapter,
    required this.text,
    required this.cropTop,
    required this.scale,
    required this.theme,
    required this.child,
    this.registry,
  });

  final String bookId;
  final int page;

  /// The chapter [page] belongs to (fixed layout: the page).
  final int chapter;

  /// Page text of the current layout.
  final PageTextCache text;
  final double cropTop;
  final double scale;
  final ReaderTheme theme;
  final Widget child;

  /// Where the page announces itself to the selection gestures.
  final PageRegistry? registry;

  @override
  ConsumerState<AnnotatedPage> createState() => _AnnotatedPageState();
}

class _AnnotatedPageState extends ConsumerState<AnnotatedPage>
    implements RegisteredPage {
  d.PageText? _text;
  PageTextCache? _source;
  int? _page;
  var _annotations = const <d.Annotation>[];
  var _underlines = const <VocabUnderline>[];

  /// What [_underlines] was computed from, by identity.
  d.PageText? _ulText;
  Set<String>? _ulSaved;
  LemmaResolver? _ulResolver;
  List<PageWord>? _ulWords;

  @override
  int get page => widget.page;

  @override
  List<VocabUnderline> get underlines => _underlines;

  @override
  d.PageText? get text => _text;

  @override
  List<d.Annotation> get annotations => _annotations;

  RenderBox? get _box {
    final r = context.findRenderObject();
    return r is RenderBox && r.attached && r.hasSize ? r : null;
  }

  @override
  ui.Rect? get globalRect {
    final box = _box;
    if (box == null) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  ui.Offset toPage(ui.Offset global) {
    final local = _box?.globalToLocal(global) ?? global;
    return Offset(
      local.dx / widget.scale,
      local.dy / widget.scale + widget.cropTop,
    );
  }

  @override
  ui.Offset toGlobal(ui.Offset p) {
    final local = Offset(
      p.dx * widget.scale,
      (p.dy - widget.cropTop) * widget.scale,
    );
    return _box?.localToGlobal(local) ?? local;
  }

  @override
  void prefetch() => _load();

  @override
  void initState() {
    super.initState();
    widget.registry?.add(this);
  }

  @override
  void didUpdateWidget(AnnotatedPage old) {
    super.didUpdateWidget(old);
    if (!identical(old.registry, widget.registry) || old.page != widget.page) {
      old.registry?.remove(this);
      widget.registry?.add(this);
    }
    if (!identical(old.text, widget.text) || old.page != widget.page) {
      _text = null;
      _source = null;
    }
  }

  @override
  void dispose() {
    widget.registry?.remove(this);
    super.dispose();
  }

  /// Whether [at] falls on this page: between its first and last glyph of the same chapter.
  static bool _onPage(d.PageText text, d.Anchor at) {
    int? first, last;
    for (final g in text.glyphs) {
      if (g.chapter != at.chapter) continue;
      first ??= g.offset;
      last = g.offset;
    }
    return first != null && at.offset >= first && at.offset <= last!;
  }

  /// Whether this page holds the last code unit of [a]'s range (separators are glyphs too, so that unit is always on
  /// some page). Selections never end at a chapter's offset 0 (the end is one past the last selected glyph); for such
  /// a range the marker goes where the next chapter begins on the same page (fixed layout), else nowhere.
  bool _holdsLastUnit(d.PageText text, d.Annotation a) {
    final end = a.range.end;
    if (end.offset > 0) {
      return text.glyphs.any(
        (g) => g.chapter == end.chapter && g.offset == end.offset - 1,
      );
    }
    return text.glyphs.any((g) => a.covers(g.chapter, g.offset)) &&
        text.glyphs.any((g) => g.chapter >= end.chapter);
  }

  /// Brings [_underlines] up to date for [text]: the exact forms at once, the lemma matches when the dictionary has
  /// answered (one batch, then this runs again).
  void _matchUnderlines(d.PageText text, Set<String> saved, LemmaResolver? r) {
    if (identical(_ulText, text) &&
        identical(_ulSaved, saved) &&
        identical(_ulResolver, r)) {
      return;
    }
    if (!identical(_ulText, text)) _ulWords = pageWords(text);
    _ulText = text;
    _ulSaved = saved;
    _ulResolver = r;
    final m = matchSaved(text, _ulWords!, saved, r);
    _underlines = m.underlines;
    if (r != null && m.pending.isNotEmpty) {
      unawaited(
        r.resolve(m.pending).then((_) {
          if (!mounted ||
              !identical(_ulText, text) ||
              !identical(_ulSaved, saved) ||
              !identical(_ulResolver, r)) {
            return;
          }
          setState(() {
            _underlines = matchSaved(text, _ulWords!, saved, r).underlines;
          });
        }),
      );
    }
  }

  void _load() {
    if (identical(_source, widget.text) && _page == widget.page) return;
    _source = widget.text;
    _page = widget.page;
    _text = null;
    final source = widget.text, page = widget.page;
    unawaited(
      source.get(page).then((t) {
        if (!mounted || !identical(source, _source) || page != _page) return;
        setState(() => _text = t);
      }, onError: (Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final annotations =
        ref
            .watch(
              chapterAnnotationsProvider((
                bookId: widget.bookId,
                chapter: widget.chapter,
              )),
            )
            .value ??
        const <d.Annotation>[];
    _annotations = annotations;
    final verifier = ref.watch(annotationVerifierProvider(widget.bookId));
    if (annotations.isNotEmpty && verifier != null) {
      unawaited(verifier.ensure(widget.chapter, annotations));
    }
    final selection = ref.watch(readerSelectionProvider(widget.bookId));
    final selected =
        selection != null && selection.touchesChapter(widget.chapter)
        ? selection
        : null;
    final ranges = annotations.where(
      (a) => a.kind != d.AnnotationKind.bookmark,
    );
    final bookmarks = annotations.where(
      (a) => a.kind == d.AnnotationKind.bookmark,
    );
    final saved = ref.watch(savedFormsProvider).value ?? const <String>{};
    final resolver = saved.isEmpty ? null : ref.watch(lemmaResolverProvider);
    if (annotations.isEmpty && selected == null && saved.isEmpty) {
      _underlines = const [];
      return widget.child;
    }
    _load();
    final text = _text;
    if (text == null) return widget.child;
    if (saved.isEmpty) {
      _underlines = const [];
    } else {
      _matchUnderlines(text, saved, resolver);
    }
    final marked = bookmarks.any((b) => _onPage(text, b.range.start));
    final theme = widget.theme;
    final painted = <PaintedRange>[
      for (final a in ranges)
        if (lineRects(glyphBoxesIn(text, a.range.start, a.range.end))
            case final rects when rects.isNotEmpty)
          PaintedRange(
            id: a.id,
            rects: rects,
            fill: ReaderHighlights.fill(theme, a.color.name),
            // After the note's last glyph only: on the page that holds it.
            marker: a.kind == d.AnnotationKind.note && _holdsLastUnit(text, a)
                ? ReaderHighlights.swatch(theme, a.color.name)
                : null,
          ),
    ];
    final selectedRects = selected == null
        ? const <ui.Rect>[]
        : lineRects(glyphBoxesIn(text, selected.start, selected.end));
    if (painted.isEmpty &&
        selectedRects.isEmpty &&
        !marked &&
        _underlines.isEmpty) {
      return widget.child;
    }
    return Stack(
      children: [
        widget.child,
        if (marked)
          Positioned(
            top: 0,
            right: BkSpacing.s8,
            child: IgnorePointer(
              // VISUAL_SPEC §3.8: the ornament bookmark, in the theme's dimmed text colour.
              child: CustomPaint(
                key: ValueKey('bookmark-mark-${widget.page}'),
                size: const Size.square(20),
                painter: OrnamentIconPainter(
                  OrnamentIcon.bookmark,
                  color: theme.dim,
                ),
              ),
            ),
          ),
        if (_underlines.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: ValueKey('vocab-${widget.page}'),
                painter: UnderlinePainter(
                  underlines: _underlines,
                  cropTop: widget.cropTop,
                  scale: widget.scale,
                  color: theme.accent,
                ),
              ),
            ),
          ),
        if (painted.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: ValueKey('ann-${widget.page}'),
                painter: AnnotationPainter(
                  ranges: painted,
                  cropTop: widget.cropTop,
                  scale: widget.scale,
                  blendMode: ReaderHighlights.blendMode(theme),
                ),
              ),
            ),
          ),
        if (selectedRects.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                key: ValueKey('sel-${widget.page}'),
                painter: AnnotationPainter(
                  ranges: [
                    PaintedRange(
                      id: 'selection',
                      rects: selectedRects,
                      fill: theme.text.withValues(alpha: 0.2),
                    ),
                  ],
                  cropTop: widget.cropTop,
                  scale: widget.scale,
                  blendMode: BlendMode.srcOver,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Paints highlight fills and note markers.
@visibleForTesting
class AnnotationPainter extends CustomPainter {
  AnnotationPainter({
    required this.ranges,
    required this.cropTop,
    required this.scale,
    required this.blendMode,
  });

  final List<PaintedRange> ranges;
  final double cropTop;
  final double scale;
  final BlendMode blendMode;

  /// Note marker radius, logical pixels.
  static const markerRadius = 3.0;

  ui.Rect _toView(ui.Rect r) => ui.Rect.fromLTRB(
    r.left * scale,
    (r.top - cropTop) * scale,
    r.right * scale,
    (r.bottom - cropTop) * scale,
  );

  /// Each range's rectangles as painted (logical pixels from the tiles' top-left), by id.
  Map<String, List<ui.Rect>> get painted => {
    for (final r in ranges) r.id: [for (final x in r.rects) _toView(x)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    for (final r in ranges) {
      final fill = Paint()
        ..color = r.fill
        ..blendMode = blendMode;
      for (final x in r.rects) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(_toView(x), const Radius.circular(2)),
          fill,
        );
      }
      final marker = r.marker;
      if (marker != null) {
        final last = _toView(r.rects.last);
        canvas.drawCircle(
          Offset(last.right + markerRadius + 1, last.top + markerRadius),
          markerRadius,
          Paint()..color = marker,
        );
      }
    }
  }

  @override
  bool shouldRepaint(AnnotationPainter old) =>
      !_listEquals(old.ranges, ranges) ||
      old.cropTop != cropTop ||
      old.scale != scale ||
      old.blendMode != blendMode;
}
