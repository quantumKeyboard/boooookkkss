import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('dark chrome', () {
    final t = BkTheme.dark();
    test('uses the tokens', () {
      expect(t.brightness, Brightness.dark);
      expect(t.scaffoldBackgroundColor, BkColors.ink);
      expect(t.colorScheme.primary, BkColors.teal);
      expect(t.colorScheme.onPrimary, BkColors.ink);
      expect(t.colorScheme.surface, BkColors.surface);
      expect(t.colorScheme.onSurface, BkColors.textHi);
      expect(t.dividerColor, BkColors.line);
    });
    test('text theme is built from the roles', () {
      expect(
        t.textTheme.bodyMedium!.fontFamily,
        'packages/design_system/Manrope',
      );
      expect(t.textTheme.bodyMedium!.color, BkColors.textHi);
      expect(
        t.textTheme.displayMedium!.fontFamily,
        'packages/design_system/Oswald',
      );
      expect(t.textTheme.bodySmall!.color, BkColors.textLo);
    });
  });
  test('light variant is a stub that still builds', () {
    final t = BkTheme.light();
    expect(t.brightness, Brightness.light);
    expect(t.colorScheme.primary, BkColors.teal);
  });
}
