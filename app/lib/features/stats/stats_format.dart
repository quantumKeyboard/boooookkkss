import 'package:domain/domain.dart' show DayKey;

/// "3 h 20 min", "45 min", "2 h": [d] rounded to whole minutes, for a caption.
String formatDuration(Duration d) {
  final minutes = (d.inSeconds / 60).round();
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// Book detail's line: "3 h 20 min remaining · based on 4 reading sessions".
String remainingCaption(Duration remaining, int sessions) {
  final time = remaining < const Duration(minutes: 1)
      ? 'Less than a minute'
      : formatDuration(remaining);
  return '$time remaining · based on $sessions reading session'
      '${sessions == 1 ? '' : 's'}';
}

/// The reader header's line: "34 % · 2 h 10 min left", or "34 %" without an estimate; null without progress.
String? readerProgressCaption(double? percent, Duration? left) {
  if (percent == null) return null;
  final pct = '${(percent * 100).round()} %';
  if (left == null) return pct;
  return left < const Duration(minutes: 1)
      ? '$pct · Less than a minute left'
      : '$pct · ${formatDuration(left)} left';
}

/// A compact total for tiles: "3 h 20 m", "45 m", "0 m".
String formatTotal(Duration d) {
  final minutes = (d.inSeconds / 60).round();
  if (minutes < 60) return '$minutes m';
  final h = minutes ~/ 60, m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m m';
}

const monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

/// "Mar 4 · 52 min" for a heatmap cell; "Mar 4 · no reading" for an empty day.
String heatmapTooltip(DateTime day, int activeSeconds) =>
    '${monthsShort[day.month - 1]} ${day.day} · '
    '${activeSeconds <= 0 ? 'no reading' : formatDuration(Duration(seconds: activeSeconds))}';

const weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "Tue 9 Dec · 42 min", "Tue 9 Dec · no reading".
String dayTooltip(DayKey day, int activeSeconds) =>
    '${weekdaysShort[day.weekday - 1]} ${day.day} ${monthsShort[day.month - 1]} · '
    '${activeSeconds <= 0 ? 'no reading' : formatDuration(Duration(seconds: activeSeconds))}';

/// "Mar 2026 · 12 h 3 min".
String monthTooltip(int year, int month, int activeSeconds) =>
    '${monthsShort[month - 1]} $year · '
    '${activeSeconds <= 0 ? 'no reading' : formatDuration(Duration(seconds: activeSeconds))}';
