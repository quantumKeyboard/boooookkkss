import 'session.dart';

/// Characters of chapter text in a standard page (layout-independent; docs/modules/stats.md).
const standardPageChars = 1500;

/// Active seconds a local day needs to count for the streak.
const streakMinSeconds = 300;

/// A local calendar date. All day arithmetic goes through UTC dates, so daylight-saving changes cannot skip or
/// repeat a day.
final class DayKey implements Comparable<DayKey> {
  const DayKey(this.year, this.month, this.day);

  /// The day of [local] (already in the viewer's time zone).
  factory DayKey.of(DateTime local) =>
      DayKey(local.year, local.month, local.day);

  final int year, month, day;

  DateTime get _utc => DateTime.utc(year, month, day);

  DayKey addDays(int n) => DayKey.of(DateTime.utc(year, month, day + n));

  /// 1 = Monday ... 7 = Sunday.
  int get weekday => _utc.weekday;

  /// The Monday of this day's week.
  DayKey get monday => addDays(1 - weekday);

  @override
  int compareTo(DayKey other) {
    final y = year.compareTo(other.year);
    if (y != 0) return y;
    final m = month.compareTo(other.month);
    return m != 0 ? m : day.compareTo(other.day);
  }

  bool operator <(DayKey o) => compareTo(o) < 0;
  bool operator >(DayKey o) => compareTo(o) > 0;
  bool operator <=(DayKey o) => compareTo(o) <= 0;
  bool operator >=(DayKey o) => compareTo(o) >= 0;

  @override
  bool operator ==(Object other) =>
      other is DayKey &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
}

/// One day of the heatmap.
final class HeatmapDay {
  const HeatmapDay({
    required this.day,
    required this.activeSeconds,
    required this.level,
  });

  final DayKey day;
  final int activeSeconds;

  /// 0 none, 1 under 15 min, 2 under 30, 3 under 60, 4 an hour or more.
  final int level;
}

/// Active time of one book.
final class BookTime {
  const BookTime({required this.bookId, required this.activeSeconds});

  final String bookId;
  final int activeSeconds;
}

/// Every number of the Stats page.
final class StatsSummary {
  const StatsSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.timeThisWeek,
    required this.booksFinished,
    required this.pagesPerHour,
    required this.heatmap,
    required this.timePerBook,
  });

  final int currentStreak, longestStreak;
  final Duration timeThisWeek;
  final int booksFinished;

  /// Over the last 30 days; null without reading.
  final double? pagesPerHour;

  /// From the Monday 52 weeks before this week's Monday to today.
  final List<HeatmapDay> heatmap;

  /// The 8 books with most time, longest first.
  final List<BookTime> timePerBook;
}

/// Progress at or past this counts as finished.
const finishedPercent = 0.98;

int heatmapLevel(int activeSeconds) {
  if (activeSeconds <= 0) return 0;
  if (activeSeconds < 15 * 60) return 1;
  if (activeSeconds < 30 * 60) return 2;
  if (activeSeconds < 60 * 60) return 3;
  return 4;
}

/// The Stats page numbers from the sessions of every device. [now] is local time; so is the day of a session
/// (its `startedAt` converted to local). [finishedPercents] holds the saved progress (0..1) of every live book.
StatsSummary computeStats({
  required Iterable<ReadingSession> sessions,
  required Iterable<double> finishedPercents,
  required DateTime now,
}) {
  final live = sessions.where((s) => !s.deleted).toList();
  final perDay = <DayKey, int>{};
  final perBook = <String, int>{};
  final dayOf = <ReadingSession, DayKey>{};
  for (final s in live) {
    final d = DayKey.of(s.startedAt.toLocal());
    dayOf[s] = d;
    perDay[d] = (perDay[d] ?? 0) + s.activeSeconds;
    perBook[s.bookId] = (perBook[s.bookId] ?? 0) + s.activeSeconds;
  }
  final today = DayKey.of(now);
  bool counts(DayKey d) => (perDay[d] ?? 0) >= streakMinSeconds;

  var current = 0;
  for (
    var d = counts(today) ? today : today.addDays(-1);
    counts(d);
    d = d.addDays(-1)
  ) {
    current++;
  }
  var longest = 0, run = 0;
  DayKey? prev;
  for (final d in (perDay.keys.where(counts).toList()..sort())) {
    run = prev != null && prev.addDays(1) == d ? run + 1 : 1;
    if (run > longest) longest = run;
    prev = d;
  }

  var week = 0;
  for (var d = today.monday; d <= today; d = d.addDays(1)) {
    week += perDay[d] ?? 0;
  }

  final since = today.addDays(-29);
  var chars = 0, secs = 0;
  for (final s in live) {
    if (dayOf[s]! >= since && dayOf[s]! <= today) {
      chars += s.charsRead;
      secs += s.activeSeconds;
    }
  }

  final heat = <HeatmapDay>[];
  for (var d = today.monday.addDays(-52 * 7); d <= today; d = d.addDays(1)) {
    final t = perDay[d] ?? 0;
    heat.add(HeatmapDay(day: d, activeSeconds: t, level: heatmapLevel(t)));
  }

  final books =
      [
        for (final e in perBook.entries)
          if (e.value > 0) BookTime(bookId: e.key, activeSeconds: e.value),
      ]..sort((a, b) {
        final c = b.activeSeconds.compareTo(a.activeSeconds);
        return c != 0 ? c : a.bookId.compareTo(b.bookId);
      });

  return StatsSummary(
    currentStreak: current,
    longestStreak: longest,
    timeThisWeek: Duration(seconds: week),
    booksFinished: finishedPercents.where((p) => p >= finishedPercent).length,
    pagesPerHour: secs == 0 || chars == 0
        ? null
        : (chars / standardPageChars) / (secs / 3600),
    heatmap: heat,
    timePerBook: books.take(8).toList(),
  );
}
