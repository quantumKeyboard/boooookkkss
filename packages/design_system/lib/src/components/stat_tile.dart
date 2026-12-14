import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';

/// A neubrutalist statistic: `surface` fill, 2 dp `line` border, radius 12, hard teal-deep offset
/// shadow, big [value] over a [label] and an optional [caption] (VISUAL_SPEC §3.10). The shadow lands
/// 4 dp right and below: keep at least 16 dp between tiles.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.value,
    required this.label,
    this.caption,
  });

  /// The number, already formatted ("12", "4.5 h").
  final String value;
  final String label;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: [label, value, ?caption].join(', '),
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: BkColors.surface,
            borderRadius: BorderRadius.circular(BkRadii.tile),
            border: Border.all(color: BkColors.line, width: 2),
            boxShadow: const [BkShadows.neubrutalist],
          ),
          child: Padding(
            padding: const EdgeInsets.all(BkSpacing.s16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: BkText.statNumber.copyWith(color: BkColors.textHi),
                ),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: BkText.label.copyWith(color: BkColors.textLo),
                ),
                if (caption != null) ...[
                  const SizedBox(height: BkSpacing.s4),
                  Text(
                    caption!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
