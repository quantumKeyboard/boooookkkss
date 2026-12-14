import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';

/// Widest text column, points (= dp in the reader).
const readerColumnMax = 680.0;

/// The design_system theme, typography and MuPDF user CSS for a book's [ReaderPrefs].
extension ReaderPrefsStyle on ReaderPrefs {
  ReaderTheme get theme => ReaderThemes.byId(themeId);

  ReaderTypography get typography => typographyAt(null);

  /// Typography for a page [width] points wide: the margins grow so the text column is at most
  /// [readerColumnMax] wide (VISUAL_SPEC §5.5, desktop).
  ReaderTypography typographyAt(double? width) => ReaderTypography(
    font: ReaderFonts.byId(fontId),
    sizePt: sizePt,
    lineHeight: lineHeight,
    marginPt: width == null ? marginPt : marginAt(width),
  );

  /// The side margin used at page [width].
  double marginAt(double width) {
    final centred = (width - readerColumnMax) / 2;
    return centred > marginPt ? centred : marginPt;
  }

  String get userCss => toUserCss(theme, typography);

  /// The user CSS for a page [width] points wide.
  String userCssAt(double width) => toUserCss(theme, typographyAt(width));
}
