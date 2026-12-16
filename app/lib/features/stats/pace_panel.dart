import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show StatsDetail;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// Pages per hour for each of the last 12 weeks (a gap where nothing was read with progress).
class PacePanel extends ConsumerWidget {
  const PacePanel({super.key});

  static const panelKey = Key('stats.pace');
  static const chartKey = Key('stats.pace.chart');
  static const weeks = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = paceChart(ref.watch(statsDetailProvider));
    return StatsPanel(
      key: panelKey,
      title: 'Reading speed',
      caption: c.caption,
      child: LineChart(
        key: chartKey,
        points: c.points,
        labelEvery: 3,
        topLabel: c.topLabel,
        semanticLabel: 'Pages per hour over the last $weeks weeks',
        emptyText: 'Not enough reading yet',
      ),
    );
  }
}

/// The points of the pace line and its labels.
({List<LineChartPoint> points, String? topLabel, String caption}) paceChart(
  StatsDetail detail,
) {
  final trend = detail.paceTrend(PacePanel.weeks);
  double top = 0;
  final points = <LineChartPoint>[];
  for (final p in trend) {
    final v = p.pagesPerHour;
    if (v != null && v > top) top = v;
    points.add(
      LineChartPoint(
        label: '${p.monday.day} ${monthsShort[p.monday.month - 1]}',
        value: v,
        tooltip:
            'Week of ${p.monday.day} ${monthsShort[p.monday.month - 1]} · '
            '${v == null ? 'no data' : '${formatPace(v)} pages/h'}',
      ),
    );
  }
  return (
    points: points,
    topLabel: top == 0 ? null : formatPace(top),
    caption: 'Pages per hour, last ${PacePanel.weeks} weeks',
  );
}
