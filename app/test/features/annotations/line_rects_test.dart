import 'dart:ui';

import 'package:boooookkkss/features/annotations/line_rects.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('glyphs on one line merge; a new line starts a new rect', () {
    final r = lineRects([
      const Rect.fromLTRB(10, 0, 20, 10),
      const Rect.fromLTRB(20, 1, 30, 11),
      const Rect.fromLTRB(30, 0, 30, 0), // separator
      const Rect.fromLTRB(32, 0, 40, 10),
      const Rect.fromLTRB(10, 12, 20, 22),
    ]);
    expect(r, [
      const Rect.fromLTRB(10, 0, 40, 11),
      const Rect.fromLTRB(10, 12, 20, 22),
    ]);
  });

  test('a run that goes back left (next column) starts a new rect', () {
    final r = lineRects([
      const Rect.fromLTRB(300, 0, 310, 10),
      const Rect.fromLTRB(10, 0, 20, 10),
    ]);
    expect(r, hasLength(2));
  });

  test('nothing in, nothing out', () => expect(lineRects(const []), isEmpty));
}
