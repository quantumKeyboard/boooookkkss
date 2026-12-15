import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'vocab_underlines.dart';

/// Paints the dotted underline of saved words in the reader theme's accent (the one teal the reader has, beside the
/// size slider): round dots 1.5 dp across, [pitch] apart, along the bottom of each word's line rectangle.
@visibleForTesting
class UnderlinePainter extends CustomPainter {
  UnderlinePainter({
    required this.underlines,
    required this.cropTop,
    required this.scale,
    required this.color,
  });

  final List<VocabUnderline> underlines;
  final double cropTop;
  final double scale;
  final Color color;

  static const dot = 1.5;
  static const pitch = 3.0;

  /// The dots of one rectangle (logical pixels from the tiles' top-left).
  static List<Offset> dotsFor(ui.Rect r, double cropTop, double scale) {
    final y = (r.bottom - cropTop) * scale - dot;
    final left = r.left * scale, right = r.right * scale;
    return [for (var x = left + dot / 2; x <= right; x += pitch) Offset(x, y)];
  }

  /// Every dot as painted.
  List<Offset> get dots => [
    for (final u in underlines)
      for (final r in u.rects) ...dotsFor(r, cropTop, scale),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (underlines.isEmpty) return;
    canvas.drawPoints(
      ui.PointMode.points,
      dots,
      Paint()
        ..color = color
        ..strokeWidth = dot
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(UnderlinePainter old) =>
      old.color != color ||
      old.cropTop != cropTop ||
      old.scale != scale ||
      !identical(old.underlines, underlines);
}
