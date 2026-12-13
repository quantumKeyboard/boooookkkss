import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';

/// Elegant serif-caps section heading (Cormorant Garamond 700, 16/20, tracking 2), with an optional
/// trailing [count] in `label` / `textLo`. The text is upper-cased here.
class SectionCaps extends StatelessWidget {
  const SectionCaps(
    this.text, {
    super.key,
    this.count,
    this.padding = EdgeInsets.zero,
  });

  /// A heading that starts a section: 32 above, 12 below.
  const SectionCaps.section(this.text, {super.key, this.count})
    : padding = const EdgeInsets.only(
        top: BkSpacing.s32,
        bottom: BkSpacing.s12,
      );

  final String text;
  final String? count;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(
              text.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BkText.sectionCaps.copyWith(color: BkColors.textHi),
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: BkSpacing.s8),
            Text(count!, style: BkText.label.copyWith(color: BkColors.textLo)),
          ],
        ],
      ),
    );
  }
}
