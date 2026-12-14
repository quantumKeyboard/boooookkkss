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

  test('wide pages centre a 680 pt column; narrow ones keep the margin', () {
    const prefs = ReaderPrefs.defaults; // 28 pt margins
    expect(prefs.marginAt(400), 28);
    expect(prefs.marginAt(736), 28);
    expect(prefs.marginAt(1280), 300);
    expect(prefs.userCssAt(1280), contains('margin: 0 300pt'));
    // MuPDF's default 2 em page sides are removed: the body margin is the only side margin.
    expect(prefs.userCssAt(400), startsWith(readerPageCss));
    expect(readerPageCss, contains('margin: 16pt 0'));
  });
}
