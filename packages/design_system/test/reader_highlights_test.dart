import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('five stable highlight ids, none of them teal', () {
    expect(ReaderHighlights.ids, ['yellow', 'green', 'blue', 'pink', 'purple']);
    for (final theme in ReaderThemes.all) {
      for (final id in ReaderHighlights.ids) {
        final swatch = ReaderHighlights.swatch(theme, id);
        expect(swatch.a, 1, reason: '$id swatch is opaque');
        expect(swatch, isNot(theme.accent));
        expect(swatch, isNot(BkColors.teal));
        final fill = ReaderHighlights.fill(theme, id);
        expect(fill.a, inExclusiveRange(0.1, 0.6), reason: '$id fill');
      }
    }
  });

  test('unknown ids fall back to yellow', () {
    final t = ReaderThemes.ink;
    expect(
      ReaderHighlights.swatch(t, 'nope'),
      ReaderHighlights.swatch(t, 'yellow'),
    );
  });

  test('dark themes use a lighter, fainter fill than light ones', () {
    final dark = ReaderHighlights.fill(ReaderThemes.ink, 'yellow');
    final light = ReaderHighlights.fill(ReaderThemes.paper, 'yellow');
    expect(dark.a, lessThan(light.a));
    expect(ReaderHighlights.blendMode(ReaderThemes.paper).name, 'multiply');
    expect(ReaderHighlights.blendMode(ReaderThemes.ink).name, 'srcOver');
  });
}
