import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('brand gradient is #5EEAD4 → #14B8A6 → #0B3B38', () {
    expect(BkGradients.brand.colors, [
      const Color(0xFF5EEAD4),
      const Color(0xFF14B8A6),
      const Color(0xFF0B3B38),
    ]);
    expect(BkGradients.brand.colors, [
      BkColors.tealLight,
      BkColors.teal,
      BkColors.tealDeep,
    ]);
    expect(BkGradients.brand.begin, Alignment.centerLeft);
    expect(BkGradients.brand.end, Alignment.centerRight);
  });

  test('brandVertical runs top to bottom with the same colours', () {
    expect(BkGradients.brandVertical.colors, BkGradients.brand.colors);
    expect(BkGradients.brandVertical.begin, Alignment.topCenter);
    expect(BkGradients.brandVertical.end, Alignment.bottomCenter);
  });

  test('hero(cover) fades from the cover colour to ink', () {
    const cover = Color(0xFF8A3B2E);
    final g = BkGradients.hero(cover);
    expect(g.colors.first, cover);
    expect(g.colors.last, BkColors.ink);
    expect(g.begin, Alignment.topCenter);
    expect(g.end, Alignment.bottomCenter);
  });
}
