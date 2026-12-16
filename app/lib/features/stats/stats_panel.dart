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

/// Tiles in equal-width columns with 16 dp between them; each row is as tall as its tallest tile.
class StatsTileGrid extends StatelessWidget {
  const StatsTileGrid({super.key, required this.columns, required this.tiles});

  final int columns;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += columns) {
      final row = tiles.sublist(i, (i + columns).clamp(0, tiles.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var c = 0; c < columns; c++) ...[
                if (c > 0) const SizedBox(width: BkSpacing.s16),
                Expanded(child: c < row.length ? row[c] : const SizedBox()),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: BkSpacing.s16),
          rows[i],
        ],
      ],
    );
  }
}
