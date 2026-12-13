/// Reader themes as data, and their conversion to MuPDF user CSS.
///
/// Reader themes are independent of the app chrome (DESIGN §6.4). In the reader, the accent appears only
/// in vocab underlines and the size slider, and there are no gradients.
///
/// **Rule: theme and user CSS style the page; they never change WHAT is drawn.** No `display:none`, no
/// generated content (`::before`, `::after`, `content:`), no `text-transform`, nothing that adds, removes or
/// recases text. libreader's page text (T108) is computed from the same layout, so a CSS that changes the
/// drawn text makes it fail. [toUserCss] is tested for this.
library;

import 'dart:ui' show Color;

import 'typography.dart';

/// One reader theme (DESIGN §6.4 values; header band, surface and accent from VISUAL_SPEC §4).
final class ReaderTheme {
  const ReaderTheme({
    required this.id,
    required this.name,
    required this.background,
    required this.text,
    required this.headerBand,
    required this.accent,
    required this.surface,
    required this.isDark,
    this.headerRule,
  });

  /// Stable id, persisted in settings.
  final String id;
  final String name;

  /// Page background.
  final Color background;

  /// Body text.
  final Color text;

  /// The slightly darker band behind the reader header.
  final Color headerBand;

  /// Vocab underlines and the size slider only.
  final Color accent;

  /// Reader sheet background.
  final Color surface;

  /// Dark theme: the sun/moon toggle shows a moon, and PDFs invert their text.
  final bool isDark;

  /// A 1 dp rule under the header band, for a theme whose band can't be darker than the page (OLED).
  final Color? headerRule;

  /// [text] at 45 %: unselected fonts, slider track and ticks.
  Color get dim => text.withValues(alpha: 0.45);

  /// [background] as libreader's `background_rgba`: `0xRRGGBBAA`, opaque, not premultiplied.
  int get engineBackgroundRgba =>
      ((background.toARGB32() & 0xFFFFFF) << 8) | 0xFF;

  @override
  String toString() => 'ReaderTheme($id)';
}

/// The six reader themes.
abstract final class ReaderThemes {
  static const ink = ReaderTheme(
    id: 'ink',
    name: 'Ink',
    background: Color(0xFF141312),
    text: Color(0xFFE6DFD3),
    headerBand: Color(0xFF0E0D0C),
    accent: Color(0xFF14B8A6),
    surface: Color(0xFF1E1D1B),
    isDark: true,
  );
  static const oled = ReaderTheme(
    id: 'oled',
    name: 'OLED',
    background: Color(0xFF000000),
    text: Color(0xFFCFC8BC),
    headerBand: Color(0xFF000000),
    accent: Color(0xFF14B8A6),
    surface: Color(0xFF121212),
    isDark: true,
    headerRule: Color(0xFF1C1C1C),
  );
  static const paper = ReaderTheme(
    id: 'paper',
    name: 'Paper',
    background: Color(0xFFFAF0E4),
    text: Color(0xFF1C1A17),
    headerBand: Color(0xFFEFE2D1),
    accent: Color(0xFF0F766E),
    surface: Color(0xFFF3E7D8),
    isDark: false,
  );
  static const sepia = ReaderTheme(
    id: 'sepia',
    name: 'Sepia',
    background: Color(0xFFF1E3C8),
    text: Color(0xFF3B2F22),
    headerBand: Color(0xFFE7D6B6),
    accent: Color(0xFF0F766E),
    surface: Color(0xFFEBDBBE),
    isDark: false,
  );
  static const dusk = ReaderTheme(
    id: 'dusk',
    name: 'Dusk',
    background: Color(0xFF1E2228),
    text: Color(0xFFD5D9DF),
    headerBand: Color(0xFF171A1F),
    accent: Color(0xFF14B8A6),
    surface: Color(0xFF272C34),
    isDark: true,
  );
  static const moss = ReaderTheme(
    id: 'moss',
    name: 'Moss',
    background: Color(0xFF18201B),
    text: Color(0xFFD9E2D6),
    headerBand: Color(0xFF121814),
    accent: Color(0xFF14B8A6),
    surface: Color(0xFF202A23),
    isDark: true,
  );

  /// In the order the reader sheet offers them.
  static const all = <ReaderTheme>[ink, oled, paper, sepia, dusk, moss];

  /// Default theme (DESIGN §6.4).
  static const defaultTheme = ink;

  /// The sun/moon toggle's initial light and dark choices.
  static const defaultLight = paper;
  static const defaultDark = ink;

  /// The theme with [id], or [defaultTheme] for an unknown id.
  static ReaderTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => defaultTheme);
}

/// Text settings that reach the book: font, size, line height, margins, indent.
final class ReaderTypography {
  const ReaderTypography({
    this.font = ReaderFonts.defaultFont,
    this.sizePt = 20,
    this.lineHeight = 1.6,
    this.marginPt = 28,
    this.firstLineIndentEm = 1.5,
  });

  final ReaderFont font;

  /// Body font size. Pass the same number as `LayoutParams.fontSizePt`.
  final double sizePt;

  /// Unitless multiple of the font size.
  final double lineHeight;

  /// Left and right page margin. At scale 1 one point is one dp.
  final double marginPt;

  /// Indent of the first line of every paragraph; paragraphs have no extra gap.
  final double firstLineIndentEm;

  ReaderTypography copyWith({
    ReaderFont? font,
    double? sizePt,
    double? lineHeight,
    double? marginPt,
    double? firstLineIndentEm,
  }) => ReaderTypography(
    font: font ?? this.font,
    sizePt: sizePt ?? this.sizePt,
    lineHeight: lineHeight ?? this.lineHeight,
    marginPt: marginPt ?? this.marginPt,
    firstLineIndentEm: firstLineIndentEm ?? this.firstLineIndentEm,
  );

  @override
  bool operator ==(Object other) =>
      other is ReaderTypography &&
      other.font == font &&
      other.sizePt == sizePt &&
      other.lineHeight == lineHeight &&
      other.marginPt == marginPt &&
      other.firstLineIndentEm == firstLineIndentEm;

  @override
  int get hashCode =>
      Object.hash(font, sizePt, lineHeight, marginPt, firstLineIndentEm);
}

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// 20 → "20", 17.5 → "17.5": no trailing ".0" in the CSS.
String _num(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// MuPDF user CSS for [theme] and [typography]: colours, font, size, line height, margins, first-line
/// indent. Every declaration is `!important` so it wins over the publisher's styles.
///
/// Styles only: it never changes what is drawn (see the library comment).
String toUserCss(ReaderTheme theme, ReaderTypography typography) {
  final family =
      '"${typography.font.family}", ${typography.font.isSerif ? 'serif' : 'sans-serif'}';
  return '''
html { background-color: ${_hex(theme.background)} !important; }
body {
  background-color: ${_hex(theme.background)} !important;
  color: ${_hex(theme.text)} !important;
  font-family: $family !important;
  font-size: ${_num(typography.sizePt)}pt !important;
  line-height: ${_num(typography.lineHeight)} !important;
  margin: 0 ${_num(typography.marginPt)}pt !important;
  padding: 0 !important;
}
body * { color: ${_hex(theme.text)} !important; background-color: transparent !important; }
p { text-indent: ${_num(typography.firstLineIndentEm)}em !important; margin-top: 0 !important; margin-bottom: 0 !important; }
''';
}
