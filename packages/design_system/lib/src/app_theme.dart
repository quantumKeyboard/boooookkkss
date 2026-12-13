/// App chrome [ThemeData] built from the tokens and type roles.
library;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';
import 'typography.dart';

abstract final class BkTheme {
  /// Dark chrome (the default). Only chrome: the reader has its own themes.
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: BkColors.teal,
      onPrimary: BkColors.ink,
      secondary: BkColors.tealLight,
      onSecondary: BkColors.ink,
      tertiary: BkColors.tealDeep,
      surface: BkColors.surface,
      onSurface: BkColors.textHi,
      onSurfaceVariant: BkColors.textLo,
      outline: BkColors.line,
      outlineVariant: BkColors.line,
      surfaceContainer: BkColors.surface2,
      surfaceContainerHigh: BkColors.surface2,
    );
    return _build(scheme, Brightness.dark);
  }

  /// Light chrome variant: a stub (DESIGN §6.1 "optional, later"). It builds but is not designed.
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: BkColors.teal,
      onPrimary: BkColors.ink,
      secondary: BkColors.tealDeep,
    );
    return _build(scheme, Brightness.light);
  }

  static ThemeData _build(ColorScheme scheme, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final hi = dark ? BkColors.textHi : BkColors.ink;
    final lo = dark ? BkColors.textLo : BkColors.textLo;
    final textTheme = TextTheme(
      displayLarge: BkText.displayXL,
      displayMedium: BkText.display,
      displaySmall: BkText.display,
      headlineMedium: BkText.sectionCaps,
      headlineSmall: BkText.sectionCaps,
      titleLarge: BkText.pillTitle,
      titleMedium: BkText.title,
      titleSmall: BkText.title,
      bodyLarge: BkText.body,
      bodyMedium: BkText.body,
      bodySmall: BkText.bodySmall,
      labelLarge: BkText.label,
      labelMedium: BkText.label,
      labelSmall: BkText.overline,
    ).apply(bodyColor: hi, displayColor: hi);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? BkColors.ink : null,
      canvasColor: dark ? BkColors.ink : null,
      dividerColor: BkColors.line,
      textTheme: textTheme.copyWith(
        bodySmall: BkText.bodySmall.copyWith(color: lo),
      ),
    );
  }
}
