import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'pressable.dart';

/// Translucent round icon button for heroes and images (back, settings, `…`). 40 dp circle, fill `textHi`
/// at 12 % (20 % pressed), 20 dp icon in `textHi`, 48 dp hit area. Disabled (null [onPressed]): 38 % opacity.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback? onPressed;

  /// Read by screen readers (there is no visible text).
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: semanticLabel,
      builder: (context, s) {
        final alpha = s.pressed ? 0.20 : (s.hovered ? 0.16 : 0.12);
        return Opacity(
          opacity: s.enabled ? 1 : 0.38,
          child: Container(
            width: BkSizes.roundButton,
            height: BkSizes.roundButton,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: BkColors.textHi.withValues(alpha: alpha),
              border: s.focused
                  ? Border.all(
                      color: BkColors.tealLight,
                      width: BkSizes.focusRing,
                    )
                  : null,
            ),
            child: Icon(icon, size: 20, color: BkColors.textHi),
          ),
        );
      },
    );
  }
}
