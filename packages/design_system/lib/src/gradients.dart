/// Brand and hero gradients (DESIGN §6.1).
library;

import 'package:flutter/painting.dart';

import 'tokens.dart';

abstract final class BkGradients {
  /// `#5EEAD4 → #14B8A6 → #0B3B38`, left to right: progress bars, streak, heatmap, pill glow.
  static const brand = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [BkColors.tealLight, BkColors.teal, BkColors.tealDeep],
  );

  /// The brand gradient top to bottom: ribbons.
  static const brandVertical = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [BkColors.tealLight, BkColors.teal, BkColors.tealDeep],
  );

  /// A book's dominant [cover] colour fading to `ink`, top to bottom (detail hero, Home card).
  static LinearGradient hero(Color cover) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [cover, BkColors.ink],
  );
}
