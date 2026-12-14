import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The body of a bottom sheet: fill `surface`, 28 dp top corners, no drag handle, 24 dp padding
/// (VISUAL_SPEC §3.9). Wrap it in whatever presents the sheet; [scrim] is the colour behind it.
/// The reader sheet passes the reader theme's `surface` as [color].
class BottomSheetSurface extends StatelessWidget {
  const BottomSheetSurface({
    super.key,
    required this.child,
    this.color = BkColors.surface,
    this.padding = const EdgeInsets.all(BkSpacing.s24),
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;

  /// The dimming behind a sheet: `ink` at 50 %.
  static final scrim = BkColors.ink.withValues(alpha: 0.5);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: BkRadii.sheetTop),
      child: Padding(padding: padding, child: child),
    );
  }
}
