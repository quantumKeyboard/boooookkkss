import 'dart:async';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' as d;
import 'package:material_ui/material_ui.dart';

import 'page_text_cache.dart';

/// The boxes (page points) of the glyphs of [hit] drawn on [page]; empty when the hit is not on it.
Future<List<ui.Rect>> hitBoxes(
  PageTextCache pages,
  int page,
  d.SearchHit hit,
) async {
  final text = await pages.get(page);
  return [
    for (final g in text.glyphs)
      if (g.chapter == hit.chapter &&
          g.offset >= hit.start &&
          g.offset < hit.end &&
          g.box.right > g.box.left)
        ui.Rect.fromLTRB(g.box.left, g.box.top, g.box.right, g.box.bottom),
  ];
}

/// Paints the highlighted search hit over the reading views' pages. The host calls [withHighlight] for every page
/// it builds; boxes are loaded once per page and hit.
mixin HitHighlights<T extends StatefulWidget> on State<T> {
  final _boxes = <int, List<ui.Rect>>{};
  final _loading = <int>{};
  d.SearchHit? _hit;
  Object? _layoutKey;

  /// Page text of the current layout.
  PageTextCache get highlightText;
  d.SearchHit? get highlightHit;
  ReaderTheme get highlightTheme;

  /// The chapter [page] belongs to (only pages of the hit's chapter are looked at).
  int chapterOfPage(int page);

  /// Forget loaded boxes when the hit or the layout ([layoutKey]) changes.
  void syncHighlight(Object? layoutKey) {
    if (highlightHit != _hit || !identical(layoutKey, _layoutKey)) {
      _hit = highlightHit;
      _layoutKey = layoutKey;
      _boxes.clear();
      _loading.clear();
    }
  }

  /// [tiles] with the hit's boxes on top. [cropTop] and [scale] map page points into the tiles' pixels.
  Widget withHighlight(
    int page,
    Widget tiles, {
    required double cropTop,
    required double scale,
  }) {
    final hit = _hit;
    if (hit == null || chapterOfPage(page) != hit.chapter) return tiles;
    final boxes = _boxes[page];
    if (boxes == null) {
      if (_loading.add(page)) {
        final key = _layoutKey;
        unawaited(
          hitBoxes(highlightText, page, hit).then(
            (b) {
              if (!mounted || hit != _hit || !identical(key, _layoutKey)) {
                return;
              }
              setState(() => _boxes[page] = b);
            },
            // A page of an older layout: the new layout fetches its own.
            onError: (Object _) => _loading.remove(page),
          ),
        );
      }
      return tiles;
    }
    if (boxes.isEmpty) return tiles;
    return Stack(
      children: [
        tiles,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              key: ValueKey('hit-$page'),
              painter: HitPainter(
                boxes: boxes,
                cropTop: cropTop,
                scale: scale,
                color: highlightTheme.text.withValues(alpha: 0.22),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fills the hit's glyph boxes.
@visibleForTesting
class HitPainter extends CustomPainter {
  HitPainter({
    required this.boxes,
    required this.cropTop,
    required this.scale,
    required this.color,
  });

  final List<ui.Rect> boxes;
  final double cropTop;
  final double scale;
  final Color color;

  /// The boxes as painted, logical pixels from the tiles' top-left.
  List<ui.Rect> get painted => [
    for (final b in boxes)
      ui.Rect.fromLTRB(
        b.left * scale,
        (b.top - cropTop) * scale,
        b.right * scale,
        (b.bottom - cropTop) * scale,
      ).inflate(1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final r in painted) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(HitPainter old) =>
      old.boxes != boxes ||
      old.cropTop != cropTop ||
      old.scale != scale ||
      old.color != color;
}
