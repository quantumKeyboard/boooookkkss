import 'dart:ui';

import 'reader_themes.dart';

/// Highlight colours in the reader (annotations, Phase 5). Ids are the stored names of domain's `HighlightColor`.
///
/// Muted marker hues; none is teal (teal in the reader belongs to vocab underlines and the size slider).
abstract final class ReaderHighlights {
  static const ids = <String>['yellow', 'green', 'blue', 'pink', 'purple'];

  static const _onLight = <String, Color>{
    'yellow': Color(0xFFF2D06B),
    'green': Color(0xFFA6CF8C),
    'blue': Color(0xFF8DB7E3),
    'pink': Color(0xFFEDA1B8),
    'purple': Color(0xFFBDA4DE),
  };

  static const _onDark = <String, Color>{
    'yellow': Color(0xFFE9C85A),
    'green': Color(0xFF8DBF72),
    'blue': Color(0xFF77A6D8),
    'pink': Color(0xFFE08AA4),
    'purple': Color(0xFFA990D0),
  };

  /// The opaque colour of [id] (toolbar dots, list bars, note markers).
  static Color swatch(ReaderTheme theme, String id) {
    final table = theme.isDark ? _onDark : _onLight;
    return table[id] ?? table['yellow']!;
  }

  /// The translucent fill painted over the text of a highlight.
  static Color fill(ReaderTheme theme, String id) =>
      swatch(theme, id).withValues(alpha: theme.isDark ? 0.3 : 0.55);

  /// How the fill is blended with the page: a marker (multiply) on light pages, a plain tint on dark ones.
  static BlendMode blendMode(ReaderTheme theme) =>
      theme.isDark ? BlendMode.srcOver : BlendMode.multiply;
}
