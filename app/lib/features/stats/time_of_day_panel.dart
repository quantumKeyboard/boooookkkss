import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show StatsDetail;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'stats_format.dart';
import 'stats_panel.dart';
import 'stats_providers.dart';

/// Which of the two charts of [TimeOfDayPanel] is shown.
enum DayView { hours, weekdays }

/// When the owner reads: active time by hour of the day, or the average by weekday.
class TimeOfDayPanel extends ConsumerStatefulWidget {
  const TimeOfDayPanel({super.key});

  static const panelKey = Key('stats.timeOfDay');
  static const chartKey = Key('stats.timeOfDay.chart');

  @override
  ConsumerState<TimeOfDayPanel> createState() => _TimeOfDayPanelState();
}

class _TimeOfDayPanelState extends ConsumerState<TimeOfDayPanel> {
  DayView _view = DayView.hours;

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(statsDetailProvider);
    final c = timeOfDayChart(detail, _view);
    return StatsPanel(
      key: TimeOfDayPanel.panelKey,
      title: 'When you read',
      caption: c.caption,
      header: SegmentedChips<DayView>(
        keyPrefix: 'stats.dayview',
        values: DayView.values,
        selected: _view,
        label: (v) => v == DayView.hours ? 'Hour of day' : 'Weekday',
        onSelected: (v) => setState(() => _view = v),
      ),
      child: BarChart(
        key: TimeOfDayPanel.chartKey,
        bars: c.bars,
        labelEvery: c.labelEvery,
        topLabel: c.topLabel,
        semanticLabel: c.semantic,
        emptyText: 'Nothing read yet',
      ),
    );
  }
}

/// What the chart of [view] shows.
({
  List<BarChartBar> bars,
  int labelEvery,
  String? topLabel,
  String caption,
  String semantic,
})
timeOfDayChart(StatsDetail detail, DayView view) {
  final bars = <BarChartBar>[];
  double top = 0;
  late String caption;
  if (view == DayView.hours) {
    for (var h = 0; h < 24; h++) {
      final s = detail.hourSeconds[h];
      if (s > top) top = s;
      bars.add(
        BarChartBar(
          label: '$h',
          value: s / 60,
          tooltip:
              '${h.toString().padLeft(2, '0')}:00 · '
              '${s < 30 ? 'no reading' : formatDuration(Duration(seconds: s.round()))}',
        ),
      );
    }
    final best = detail.busiestHour;
    caption = best == null ? 'All time' : 'Mostly in the ${partOfDay(best)}';
  } else {
    var bestDay = -1;
    for (var i = 0; i < 7; i++) {
      final s = detail.weekdayAverageSeconds(i);
      if (s > top) {
        top = s;
        bestDay = i;
      }
      bars.add(
        BarChartBar(
          label: weekdaysShort[i].substring(0, 1),
          value: s / 60,
          tooltip:
              '${weekdaysLong[i]}s · '
              '${s < 30 ? 'no reading' : '${formatDuration(Duration(seconds: s.round()))} on average'}',
        ),
      );
    }
    caption = bestDay < 0
        ? 'Average per day'
        : 'Most on ${weekdaysLong[bestDay]}s';
  }
  return (
    bars: bars,
    labelEvery: view == DayView.hours ? 3 : 1,
    topLabel: top < 30 ? null : formatTotal(Duration(seconds: top.round())),
    caption: caption,
    semantic: view == DayView.hours
        ? 'Reading time by hour of the day'
        : 'Average reading time by weekday',
  );
}
