import 'package:flutter/widgets.dart';

import '../gradients.dart';
import '../tokens.dart';
import 'pressable.dart';

/// Reading progress: 8 dp tall, radius 4, `line` track, brand-gradient fill from the left. [value] is
/// clamped to 0–1; 0 shows the track only. Changes animate (base / easeOutCubic) unless the OS asks
/// for reduced motion.
class GradientProgressBar extends StatelessWidget {
  const GradientProgressBar({
    super.key,
    required this.value,
    this.semanticLabel = 'Progress',
  });

  final double value;
  final String semanticLabel;

  static const double height = 8;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel,
      value: '${(v * 100).round()} percent',
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: SizedBox(
            height: height,
            child: ColoredBox(
              color: BkColors.line,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: v),
                duration: motionDuration(context, BkMotion.base),
                curve: BkMotion.curve,
                builder: (context, t, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: t,
                    child: t <= 0
                        ? const SizedBox.shrink()
                        : DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: BkGradients.brand,
                              borderRadius: BorderRadius.circular(height / 2),
                            ),
                            child: const SizedBox.expand(),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
