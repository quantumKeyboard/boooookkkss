import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';

/// A wide neubrutalist tile (same look as [StatTile]) with a caps title, a caption and a [child]; the shell of every
/// panel on the Stats page.
class StatsPanel extends StatelessWidget {
  const StatsPanel({
    super.key,
    required this.title,
    required this.caption,
    required this.child,
    this.header,
  });

  final String title, caption;
  final Widget child;

  /// Under the title row, above [child] (a range toggle).
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: BkColors.surface,
        borderRadius: BorderRadius.circular(BkRadii.tile),
        border: Border.all(color: BkColors.line, width: 2),
        boxShadow: const [BkShadows.neubrutalist],
      ),
      child: Padding(
        padding: const EdgeInsets.all(BkSpacing.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: SectionCaps(title)),
                Flexible(
                  child: Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                  ),
                ),
              ],
            ),
            if (header != null) ...[
              const SizedBox(height: BkSpacing.s8),
              header!,
            ],
            const SizedBox(height: BkSpacing.s16),
            child,
          ],
        ),
      ),
    );
  }
}
