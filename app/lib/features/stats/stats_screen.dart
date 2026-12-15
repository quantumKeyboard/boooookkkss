import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show LibraryEntry;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/form_factor.dart';
import '../library/library_providers.dart' show libraryEntriesProvider;
import '../../shell/screen_top_bar.dart';
import 'stats_format.dart';
import 'stats_providers.dart';

/// The Stats page (VISUAL_SPEC §5.8): soft-neubrutalist tiles over the sessions of every device.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  static const streakKey = Key('stats.streak');
  static const weekKey = Key('stats.week');
  static const finishedKey = Key('stats.finished');
  static const pagesKey = Key('stats.pages');
  static const heatmapKey = Key('stats.heatmap');
  static const timePerBookKey = Key('stats.timePerBook');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final stats = ref.watch(statsSummaryProvider);
    final gutter = phone ? BkSpacing.phoneGutter : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final pph = stats.pagesPerHour;
    final titles = <String, String>{
      // Removed books keep their name in the history (T730).
      ...?ref.watch(allBookTitlesProvider).value,
      for (final e
          in ref.watch(libraryEntriesProvider).value ?? const <LibraryEntry>[])
        e.book.id: e.book.title ?? 'Untitled',
    };
    final tiles = <Widget>[
      StatTile(
        key: streakKey,
        value: '${stats.currentStreak}',
        label: 'Day streak',
        caption: 'Longest ${stats.longestStreak}',
      ),
      StatTile(
        key: weekKey,
        value: formatTotal(stats.timeThisWeek),
        label: 'Time this week',
        caption: 'Since Monday',
      ),
      StatTile(
        key: finishedKey,
        value: '${stats.booksFinished}',
        label: 'Books finished',
        caption: 'All time',
      ),
      StatTile(
        key: pagesKey,
        value: pph == null ? '—' : pph.toStringAsFixed(pph < 10 ? 1 : 0),
        label: 'Pages per hour',
        caption: 'Last 30 days',
      ),
    ];
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ScreenTopBar(title: 'Stats'),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                gutter,
                BkSpacing.s8,
                gutter + 4, // the tiles' offset shadow
                bottom + BkSpacing.s24,
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1080),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TileGrid(columns: phone ? 2 : 4, tiles: tiles),
                      const SizedBox(height: BkSpacing.s16),
                      _Panel(
                        key: heatmapKey,
                        title: 'Last 12 months',
                        caption:
                            '${stats.heatmap.where((d) => d.activeSeconds > 0).length} '
                            'days read',
                        child: HeatmapGrid(
                          cells: [
                            for (final d in stats.heatmap)
                              HeatmapCell(
                                date: DateTime(
                                  d.day.year,
                                  d.day.month,
                                  d.day.day,
                                ),
                                level: d.level,
                                tooltip: heatmapTooltip(
                                  DateTime(d.day.year, d.day.month, d.day.day),
                                  d.activeSeconds,
                                ),
                              ),
                          ],
                          semanticLabel:
                              'Reading activity over the last 12 months',
                        ),
                      ),
                      const SizedBox(height: BkSpacing.s16),
                      _Panel(
                        key: timePerBookKey,
                        title: 'Time per book',
                        caption: 'All time',
                        child: TimeBars(
                          rows: [
                            for (final b in stats.timePerBook)
                              TimeBarRow(
                                label: titles[b.bookId] ?? 'Unknown book',
                                value: formatTotal(
                                  Duration(seconds: b.activeSeconds),
                                ),
                                fraction:
                                    b.activeSeconds /
                                    stats.timePerBook.first.activeSeconds,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tiles in equal-width columns with 16 dp between them; each row is as tall as its tallest tile.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.columns, required this.tiles});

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

/// A wide neubrutalist tile (same look as [StatTile]) with a caps title, a caption and a [child].
class _Panel extends StatelessWidget {
  const _Panel({
    super.key,
    required this.title,
    required this.caption,
    required this.child,
  });

  final String title, caption;
  final Widget child;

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
                Text(
                  caption,
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ],
            ),
            const SizedBox(height: BkSpacing.s16),
            child,
          ],
        ),
      ),
    );
  }
}
