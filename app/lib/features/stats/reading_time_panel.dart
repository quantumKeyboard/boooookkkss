import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show StatsDetail;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// Reading time per day (a week), per day (30 days) or per month (a year), with a Week / Month / Year toggle.
class ReadingTimePanel extends ConsumerWidget {
  const ReadingTimePanel({super.key, this.bookId});

  /// One book's sessions instead of all of them (the book stats page).
  final String? bookId;

  static const panelKey = Key('stats.readingTime');
  static const chartKey = Key('stats.readingTime.chart');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = ref.watch(readingRangeProvider);
    final id = bookId;
    final detail = id == null
        ? ref.watch(statsDetailProvider)
        : ref.watch(bookStatsDetailProvider(id));
    final c = readingTimeChart(detail, range);
    return StatsPanel(
      key: panelKey,
      title: 'Reading time',
      caption: c.caption,
      header: SegmentedChips<ReadingRange>(
        keyPrefix: 'stats.range',
        values: ReadingRange.values,
        selected: range,
        label: (r) => switch (r) {
          ReadingRange.week => 'Week',
          ReadingRange.month => 'Month',
          ReadingRange.year => 'Year',
        },
        onSelected: ref.read(readingRangeProvider.notifier).choose,
      ),
      child: BarChart(
        key: chartKey,
        bars: c.bars,
        labelEvery: c.labelEvery,
        topLabel: c.topLabel,
        semanticLabel: c.semantic,
        emptyText: 'Nothing read in this period',
      ),
    );
  }
}

/// What the chart for [range] shows.
({
  List<BarChartBar> bars,
  int labelEvery,
  String? topLabel,
  String caption,
  String semantic,
})
readingTimeChart(StatsDetail detail, ReadingRange range) {
  final bars = <BarChartBar>[];
  var total = 0;
  var top = 0;
  switch (range) {
    case ReadingRange.week:
      for (final b in detail.lastDays(7)) {
        bars.add(
          BarChartBar(
            label: weekdaysShort[b.day.weekday - 1].substring(0, 1),
            value: b.activeSeconds / 60,
            tooltip: dayTooltip(b.day, b.activeSeconds),
          ),
        );
        total += b.activeSeconds;
        if (b.activeSeconds > top) top = b.activeSeconds;
      }
    case ReadingRange.month:
      for (final b in detail.lastDays(30)) {
        bars.add(
          BarChartBar(
            label: '${b.day.day}',
            value: b.activeSeconds / 60,
            tooltip: dayTooltip(b.day, b.activeSeconds),
          ),
        );
        total += b.activeSeconds;
        if (b.activeSeconds > top) top = b.activeSeconds;
      }
    case ReadingRange.year:
      for (final b in detail.lastMonths(12)) {
        bars.add(
          BarChartBar(
            label: monthsShort[b.month - 1].substring(0, 1),
            value: b.activeSeconds / 60,
            tooltip: monthTooltip(b.year, b.month, b.activeSeconds),
          ),
        );
        total += b.activeSeconds;
        if (b.activeSeconds > top) top = b.activeSeconds;
      }
  }
  final what = switch (range) {
    ReadingRange.week => 'Last 7 days',
    ReadingRange.month => 'Last 30 days',
    ReadingRange.year => 'Last 12 months',
  };
  return (
    bars: bars,
    labelEvery: range == ReadingRange.month ? 5 : 1,
    topLabel: top == 0 ? null : formatTotal(Duration(seconds: top)),
    caption: total == 0
        ? what
        : '$what · ${formatTotal(Duration(seconds: total))}',
    semantic: '$what: ${formatTotal(Duration(seconds: total))} read',
  );
}
