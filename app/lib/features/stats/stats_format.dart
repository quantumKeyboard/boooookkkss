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

/// A count for a tile: "842", "1,240", "12.4k", "1.2M".
String formatCount(int n) {
  if (n < 1000) return '$n';
  if (n < 10000) {
    final t = n.toString();
    return '${t.substring(0, t.length - 3)},${t.substring(t.length - 3)}';
  }
  if (n < 1000000) return '${(n / 1000).toStringAsFixed(1)}k';
  return '${(n / 1000000).toStringAsFixed(1)}M';
}

/// "Dec 9" for a record's caption.
String dayLabel(DayKey d) => '${monthsShort[d.month - 1]} ${d.day}, ${d.year}';

/// "morning", "afternoon", "evening" or "night" for a local [hour] (0..23).
String partOfDay(int hour) {
  if (hour >= 5 && hour < 12) return 'morning';
  if (hour >= 12 && hour < 17) return 'afternoon';
  if (hour >= 17 && hour < 22) return 'evening';
  return 'night';
}

const weekdaysLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Pages per hour: one decimal under 10, else whole.
String formatPace(double v) => v.toStringAsFixed(v < 10 ? 1 : 0);

/// "Dec 9" for a moment (local time).
String shortDate(DateTime t) => '${monthsShort[t.month - 1]} ${t.day}';

/// A short total for a big tile: "45 m", "2.6 h", "120 h".
String formatTotalShort(Duration d) {
  final minutes = (d.inSeconds / 60).round();
  if (minutes < 60) return '$minutes m';
  final h = minutes / 60;
  return h >= 100 ? '${h.round()} h' : '${h.toStringAsFixed(1)} h';
}
