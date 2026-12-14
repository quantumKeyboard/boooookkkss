import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';

/// The design_system theme, typography and MuPDF user CSS for a book's [ReaderPrefs].
extension ReaderPrefsStyle on ReaderPrefs {
  ReaderTheme get theme => ReaderThemes.byId(themeId);

  ReaderTypography get typography => ReaderTypography(
    font: ReaderFonts.byId(fontId),
    sizePt: sizePt,
    lineHeight: lineHeight,
    marginPt: marginPt,
  );

  String get userCss => toUserCss(theme, typography);
}
