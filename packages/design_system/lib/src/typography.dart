/// Typography: Oswald (display), Cormorant Garamond (section caps), Manrope (UI), and the reader fonts.
///
/// All fonts are OFL, bundled under `assets/fonts/` (see `SOURCES.md` there), and are **variable**
/// fonts except OpenDyslexic, so weights are set through the `wght` axis ([FontVariation]) as well as
/// [FontWeight]. Roles carry no colour; components choose it. Caps roles expect an already upper-cased
/// string (Flutter has no text-transform).
library;

import 'package:flutter/painting.dart';

/// Family names as declared in `pubspec.yaml` (without the package prefix).
abstract final class BkFonts {
  static const package = 'design_system';

  static const oswald = 'Oswald';
  static const cormorantGaramond = 'CormorantGaramond';
  static const manrope = 'Manrope';
  static const andadaPro = 'AndadaPro';
  static const lora = 'Lora';
  static const literata = 'Literata';
  static const raleway = 'Raleway';
  static const openDyslexic = 'OpenDyslexic';

  /// Every bundled family.
  static const all = <String>[
    oswald,
    cormorantGaramond,
    manrope,
    andadaPro,
    lora,
    literata,
    raleway,
    openDyslexic,
  ];
}

TextStyle _role(
  String family,
  double size,
  double line,
  int weight, {
  double tracking = 0,
  List<FontFeature>? features,
}) => TextStyle(
  fontFamily: family,
  package: BkFonts.package,
  fontSize: size,
  height: line / size,
  fontWeight: FontWeight.values[weight ~/ 100 - 1],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  letterSpacing: tracking == 0 ? null : tracking,
  fontFeatures: features,
);

/// Type roles of VISUAL_SPEC §2.2.
abstract final class BkText {
  /// Home continue card, desktop detail title. Caps.
  static final displayXL = _role(BkFonts.oswald, 40, 44, 600);

  /// Detail title (phone), screen titles. Caps.
  static final display = _role(BkFonts.oswald, 28, 32, 600);

  /// Big numbers in stat tiles; tabular figures.
  static final statNumber = _role(
    BkFonts.oswald,
    40,
    44,
    700,
    features: const [FontFeature.tabularFigures()],
  );

  /// Title in the continue pill, detail author. Caps.
  static final pillTitle = _role(BkFonts.oswald, 16, 20, 500, tracking: 0.4);

  /// "boooookkkss", always lowercase.
  static final wordmark = _role(BkFonts.oswald, 20, 24, 600, tracking: 0.4);

  /// Section headings. Caps.
  static final sectionCaps = _role(
    BkFonts.cormorantGaramond,
    16,
    20,
    700,
    tracking: 2,
  );

  /// Vault card headword.
  static final vaultWord = _role(BkFonts.cormorantGaramond, 28, 32, 600);

  /// Reader header, list titles.
  static final title = _role(BkFonts.manrope, 17, 24, 700);

  /// Default UI text.
  static final body = _role(BkFonts.manrope, 15, 22, 500);

  /// Secondary UI text (usually `textLo`).
  static final bodySmall = _role(BkFonts.manrope, 13, 18, 500);

  /// Percentages, chips, tab labels.
  static final label = _role(BkFonts.manrope, 12, 16, 600);

  /// "CONTINUE READING FROM PAGE 22". Caps.
  static final overline = _role(BkFonts.manrope, 11, 14, 700, tracking: 0.8);

  /// Every role (for tests and the gallery).
  static final all = <TextStyle>[
    displayXL,
    display,
    statNumber,
    pillTitle,
    wordmark,
    sectionCaps,
    vaultWord,
    title,
    body,
    bodySmall,
    label,
    overline,
  ];
}

/// A font the reader can use for book text (DESIGN §6.2).
final class ReaderFont {
  const ReaderFont({
    required this.id,
    required this.label,
    required this.family,
    required this.isSerif,
  });

  /// Stable id, persisted in settings.
  final String id;

  /// Name shown in the reader sheet.
  final String label;

  /// Family name as in `pubspec.yaml` (without the package prefix); also the CSS `font-family` name.
  final String family;

  /// Serif or sans: picks the generic fallback in user CSS.
  final bool isSerif;

  /// A text style in this font. [color] is left to the caller.
  TextStyle style({
    required double size,
    double lineHeight = 1.6,
    int weight = 400,
    Color? color,
  }) => TextStyle(
    fontFamily: family,
    package: BkFonts.package,
    fontSize: size,
    height: lineHeight,
    fontWeight: FontWeight.values[weight ~/ 100 - 1],
    fontVariations: [FontVariation('wght', weight.toDouble())],
    color: color,
  );

  @override
  String toString() => 'ReaderFont($id)';
}

/// The six reader fonts, in the order the reader sheet shows them.
abstract final class ReaderFonts {
  static const andadaPro = ReaderFont(
    id: 'andada-pro',
    label: 'Andada Pro',
    family: BkFonts.andadaPro,
    isSerif: true,
  );
  static const lora = ReaderFont(
    id: 'lora',
    label: 'Lora',
    family: BkFonts.lora,
    isSerif: true,
  );
  static const literata = ReaderFont(
    id: 'literata',
    label: 'Literata',
    family: BkFonts.literata,
    isSerif: true,
  );
  static const manrope = ReaderFont(
    id: 'manrope',
    label: 'Manrope',
    family: BkFonts.manrope,
    isSerif: false,
  );
  static const raleway = ReaderFont(
    id: 'raleway',
    label: 'Raleway',
    family: BkFonts.raleway,
    isSerif: false,
  );
  static const openDyslexic = ReaderFont(
    id: 'open-dyslexic',
    label: 'OpenDyslexic',
    family: BkFonts.openDyslexic,
    isSerif: false,
  );

  static const all = <ReaderFont>[
    andadaPro,
    lora,
    literata,
    manrope,
    raleway,
    openDyslexic,
  ];

  /// Default (INSPIRATIONS: Literata 20 sp).
  static const defaultFont = literata;

  /// The font with [id], or [defaultFont] for an unknown id (e.g. a setting from a newer version).
  static ReaderFont byId(String id) =>
      all.firstWhere((f) => f.id == id, orElse: () => defaultFont);
}
