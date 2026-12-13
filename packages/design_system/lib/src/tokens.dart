/// Design tokens: the single source of colours, radii, spacing, shadows and motion.
///
/// Colours are exactly DESIGN §6.1 (a unit test reads the table from `docs/DESIGN.md` and compares).
/// `app/` and every component use these names; a raw colour literal outside this package is a bug.
library;

import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// App-chrome colours (DESIGN §6.1).
abstract final class BkColors {
  /// App background.
  static const ink = Color(0xFF0A0B0B);

  /// Sheets, cards, sidebar.
  static const surface = Color(0xFF141716);

  /// Raised elements: pill, tab bar, search field.
  static const surface2 = Color(0xFF1D2120);

  /// Borders, dividers, progress-bar tracks, neubrutalist outlines.
  static const line = Color(0xFF2A2F2E);

  /// Primary accent.
  static const teal = Color(0xFF14B8A6);

  /// Highlights, active states.
  static const tealLight = Color(0xFF5EEAD4);

  /// Gradient ends, neubrutalist shadows, heatmap low.
  static const tealDeep = Color(0xFF0B3B38);

  /// Primary text on dark.
  static const textHi = Color(0xFFEDEBE6);

  /// Secondary text, inactive icons.
  static const textLo = Color(0xFF9AA3A1);
}

/// Corner radii in dp (module spec + VISUAL_SPEC §2.3).
abstract final class BkRadii {
  /// Top corners of sheets.
  static const double sheet = 28;

  /// Cards.
  static const double card = 16;

  /// Pills (the continue pill).
  static const double pill = 28;

  /// Buttons: fully rounded.
  static const double button = 999;

  /// Stat tiles.
  static const double tile = 12;

  /// Book covers.
  static const double cover = 8;

  /// Sheet shape: rounded top only.
  static const sheetTop = BorderRadius.vertical(top: Radius.circular(sheet));
}

/// The 4-pt spacing scale in dp (VISUAL_SPEC §2.3).
abstract final class BkSpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;

  /// Every step, ascending.
  static const scale = <double>[s4, s8, s12, s16, s20, s24, s32, s40, s48];

  /// Side padding of phone screens.
  static const double phoneGutter = s20;

  /// Content padding of desktop screens.
  static const double desktopGutter = s32;
}

/// Shadows (VISUAL_SPEC §2.3).
abstract final class BkShadows {
  /// Soft shadow under covers.
  static const cover = BoxShadow(
    color: Color(0x73000000), // black α0.45
    offset: Offset(0, 8),
    blurRadius: 20,
  );

  /// Pull-out shadow while a cover is lifted (DESIGN §4.2).
  static const coverLift = BoxShadow(
    color: Color(0x8C000000), // black α0.55
    offset: Offset(0, 16),
    blurRadius: 32,
  );

  /// Chunky hard offset shadow of neubrutalist stat tiles.
  static const neubrutalist = BoxShadow(
    color: BkColors.tealDeep,
    offset: Offset(4, 4),
    blurRadius: 0,
  );

  /// Blur sigma of the glow behind the continue pill.
  static const double pillGlowSigma = 24;

  /// Opacity of the glow behind the continue pill.
  static const double pillGlowAlpha = 0.45;

  /// Offset of the glow behind the continue pill.
  static const pillGlowOffset = Offset(0, 8);
}

/// Motion (DESIGN §6.7). Components must also honour the OS "reduce motion" setting.
abstract final class BkMotion {
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 360);
  static const Curve curve = Curves.easeOutCubic;
}

/// Control sizes shared by several components (VISUAL_SPEC §2.3).
abstract final class BkSizes {
  /// Minimum hit area of any control.
  static const double hitArea = 48;

  /// Drawn diameter of a [RoundIconButton] and top-bar buttons.
  static const double roundButton = 40;

  /// Desktop focus ring.
  static const double focusRing = 2;
}
