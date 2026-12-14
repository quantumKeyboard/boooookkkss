import 'package:boooookkkss/features/reader/reader_style.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ReaderPrefs.defaults agree with design_system defaults', () {
    const d = ReaderPrefs.defaults;
    expect(d.theme, ReaderThemes.defaultTheme);
    expect(d.lightThemeId, ReaderThemes.defaultLight.id);
    expect(d.darkThemeId, ReaderThemes.defaultDark.id);
    expect(d.typography, const ReaderTypography());
  });

  test('user CSS follows the prefs', () {
    final css = ReaderPrefs.defaults
        .copyWith(fontId: 'lora', sizePt: 17)
        .userCss;
    expect(css, contains('"Lora"'));
    expect(css, contains('font-size: 17pt'));
  });
}
