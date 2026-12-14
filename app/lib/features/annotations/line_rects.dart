import 'dart:ui' show Rect;

/// Glyph boxes (in reading order) merged into one rectangle per run on a line, for painting ranges.
/// Empty boxes (separators) are skipped.
List<Rect> lineRects(Iterable<Rect> boxes) {
  final out = <Rect>[];
  for (final b in boxes) {
    if (b.width <= 0 || b.height <= 0) continue;
    if (out.isNotEmpty) {
      final last = out.last;
      final overlap =
          (b.bottom < last.bottom ? b.bottom : last.bottom) -
          (b.top > last.top ? b.top : last.top);
      final minH = b.height < last.height ? b.height : last.height;
      if (overlap > minH * 0.5 && b.left >= last.left - 1) {
        out[out.length - 1] = last.expandToInclude(b);
        continue;
      }
    }
    out.add(b);
  }
  return out;
}
