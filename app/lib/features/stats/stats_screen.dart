import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show DayKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shell/form_factor.dart';
import '../../shell/screen_top_bar.dart';
import 'daily_goal.dart';
import 'finished_panel.dart';
import 'pace_panel.dart';
import 'reading_time_panel.dart';
import 'sessions_sheet.dart' show showDaySessions;
import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';
import 'time_of_day_panel.dart';
import 'time_per_book_panel.dart';

/// The Stats page (VISUAL_SPEC §5.8): soft-neubrutalist tiles over the sessions of every device.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  static const streakKey = Key('stats.streak');
  static const weekKey = Key('stats.week');
  static const finishedKey = Key('stats.finished');
  static const pagesKey = Key('stats.pages');
  static const heatmapKey = Key('stats.heatmap');
  static const totalKey = Key('stats.record.total');
  static const wordsKey = Key('stats.record.words');
  static const pagesReadKey = Key('stats.record.pages');
  static const sessionsKey = Key('stats.record.sessions');
  static const averageKey = Key('stats.record.average');
  static const longestKey = Key('stats.record.longest');
  static const bestDayKey = Key('stats.record.bestDay');
  static const speedKey = Key('stats.record.speed');
  static const timePerBookKey = Key('stats.timePerBook');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(formFactorProvider) == FormFactor.phone;
    final stats = ref.watch(statsSummaryProvider);
    final gutter = phone ? BkSpacing.phoneGutter : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final pph = stats.pagesPerHour;
    final rec = ref.watch(statsDetailProvider).records;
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
    final records = rec.sessions == 0
        ? const <Widget>[]
        : <Widget>[
            StatTile(
              key: totalKey,
              value: formatTotalShort(Duration(seconds: rec.totalSeconds)),
              label: 'Total time read',
              caption:
                  '${formatTotal(Duration(seconds: rec.totalSeconds))} · ${rec.activeDays} days',
            ),
            StatTile(
              key: wordsKey,
              value: formatCount(rec.words),
              label: 'Words read',
              caption: 'About',
            ),
            StatTile(
              key: pagesReadKey,
              value: formatCount(rec.pages),
              label: 'Pages read',
              caption: 'Standard pages',
            ),
            StatTile(
              key: sessionsKey,
              value: formatCount(rec.sessions),
              label: 'Sessions',
              caption: 'All time',
            ),
            StatTile(
              key: averageKey,
              value: formatTotal(Duration(seconds: rec.averageSessionSeconds)),
              label: 'Average session',
              caption: 'Active time',
            ),
            StatTile(
              key: longestKey,
              value: formatTotal(Duration(seconds: rec.longestSessionSeconds)),
              label: 'Longest session',
              caption: 'Active time',
            ),
            StatTile(
              key: bestDayKey,
              value: formatTotal(Duration(seconds: rec.bestDaySeconds)),
              label: 'Best day',
              caption: rec.bestDay == null ? '' : dayLabel(rec.bestDay!),
            ),
            StatTile(
              key: speedKey,
              value: rec.wordsPerMinute == null
                  ? '—'
                  : rec.wordsPerMinute!.round().toString(),
              label: 'Words per minute',
              caption: 'All time',
            ),
          ];
    final heatmap = StatsPanel(
      key: heatmapKey,
      title: 'Last 12 months',
      caption:
          '${stats.heatmap.where((d) => d.activeSeconds > 0).length} '
          'days read',
      child: HeatmapGrid(
        onCellTap: (date) =>
            unawaited(showDaySessions(context, DayKey.of(date))),
        cells: [
          for (final d in stats.heatmap)
            HeatmapCell(
              date: DateTime(d.day.year, d.day.month, d.day.day),
              level: d.level,
              tooltip: heatmapTooltip(
                DateTime(d.day.year, d.day.month, d.day.day),
                d.activeSeconds,
              ),
            ),
        ],
        semanticLabel: 'Reading activity over the last 12 months',
      ),
    );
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
                      StatsTileGrid(columns: phone ? 2 : 4, tiles: tiles),
                      if (!phone && records.isNotEmpty) ...[
                        const SizedBox(height: BkSpacing.s24),
                        const SectionCaps('Records'),
                        const SizedBox(height: BkSpacing.s12),
                        StatsTileGrid(columns: 4, tiles: records),
                      ],
                      if (phone) ...[
                        const SizedBox(height: BkSpacing.s16),
                        const DailyGoalPanel(),
                        const SizedBox(height: BkSpacing.s16),
                        const ReadingTimePanel(),
                        if (records.isNotEmpty) ...[
                          const SizedBox(height: BkSpacing.s24),
                          const SectionCaps('Records'),
                          const SizedBox(height: BkSpacing.s12),
                          StatsTileGrid(columns: 2, tiles: records),
                        ],
                      ],
                      const SizedBox(height: BkSpacing.s16),
                      heatmap,
                      const SizedBox(height: BkSpacing.s16),
                      if (phone) ...[
                        const TimeOfDayPanel(),
                        const SizedBox(height: BkSpacing.s16),
                        const PacePanel(),
                        const SizedBox(height: BkSpacing.s16),
                        const TimePerBookPanel(),
                        const SizedBox(height: BkSpacing.s16),
                        const FinishedPanel(),
                      ] else
                        // Two columns of panels under the heatmap (VISUAL_SPEC §5.8).
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  ReadingTimePanel(),
                                  SizedBox(height: BkSpacing.s16),
                                  TimeOfDayPanel(),
                                  SizedBox(height: BkSpacing.s16),
                                  TimePerBookPanel(),
                                ],
                              ),
                            ),
                            SizedBox(width: BkSpacing.s16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DailyGoalPanel(),
                                  SizedBox(height: BkSpacing.s16),
                                  PacePanel(),
                                  SizedBox(height: BkSpacing.s16),
                                  FinishedPanel(),
                                ],
                              ),
                            ),
                          ],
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
