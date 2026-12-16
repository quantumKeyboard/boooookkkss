// The private maps are named parameters of the private constructor, so they cannot be initializing formals.
// ignore_for_file: prefer_initializing_formals

import 'session.dart';
import 'stats.dart';

/// Characters in a word for the "words read" figure (stats.md: 1,500 chars = 250 words).
const charsPerWord = 6;

/// Active time of one local day.
final class DayBucket {
  const DayBucket(this.day, this.activeSeconds);
  final DayKey day;
  final int activeSeconds;
}

/// Active time of one calendar month.
final class MonthBucket {
  const MonthBucket(this.year, this.month, this.activeSeconds);
  final int year, month, activeSeconds;
}

/// Reading speed of one week (null where nothing with text progress was read).
final class PacePoint {
  const PacePoint(this.monday, this.pagesPerHour, this.activeSeconds);
  final DayKey monday;
  final double? pagesPerHour;
  final int activeSeconds;
}

/// Totals over every session.
final class Records {
  const Records({
    required this.totalSeconds,
    required this.totalChars,
    required this.sessions,
    required this.longestSessionSeconds,
    required this.bestDay,
    required this.bestDaySeconds,
    required this.activeDays,
    this.firstReadAt,
    this.lastReadAt,
  });

  static const empty = Records(
    totalSeconds: 0,
    totalChars: 0,
    sessions: 0,
    longestSessionSeconds: 0,
    bestDay: null,
    bestDaySeconds: 0,
    activeDays: 0,
  );

  final int totalSeconds, totalChars, sessions, longestSessionSeconds;

  /// The local day with most reading; null without reading.
  final DayKey? bestDay;
  final int bestDaySeconds;

  /// Days with any reading.
  final int activeDays;

  /// The start of the earliest session and the end of the latest; null without reading.
  final DateTime? firstReadAt, lastReadAt;

  /// Words read, from the stats.md convention (about).
  int get words => totalChars ~/ charsPerWord;

  /// Pages in the layout-independent sense (1,500 chars).
  int get pages => totalChars ~/ standardPageChars;

  int get averageSessionSeconds => sessions == 0 ? 0 : totalSeconds ~/ sessions;

  /// Words per minute over the time that moved the position; null without data.
  double? get wordsPerMinute => totalSeconds == 0 || totalChars == 0
      ? null
      : (totalChars / charsPerWord) / (totalSeconds / 60);
}

/// The extra numbers of the Stats page, all from one pass over the sessions (stats.md "Extra stats").
final class StatsDetail {
  StatsDetail._({
    required this.today,
    required this.records,
    required Map<int, int> perDay,
    required Map<int, int> perMonth,
    required Map<int, int> weekChars,
    required Map<int, int> weekSeconds,
    required this.hourSeconds,
    required this.weekdaySeconds,
    required this.weekdayOccurrences,
  }) : _perDay = perDay,
       _perMonth = perMonth,
       _weekChars = weekChars,
       _weekSeconds = weekSeconds;

  final DayKey today;
  final Records records;
  final Map<int, int> _perDay; // by day number (days since 1970-01-01, local)
  final Map<int, int> _perMonth; // year * 12 + (month - 1)
  final Map<int, int> _weekChars,
      _weekSeconds; // by the day number of the Monday

  /// 24 entries, local hour of day. A session's active seconds are split in proportion to the wall time it spent
  /// in each hour.
  final List<double> hourSeconds;

  /// Index 0 = Monday ... 6 = Sunday; total active seconds on that weekday.
  final List<int> weekdaySeconds;

  /// How many of that weekday lie between the first reading day and today (at least 1 where there is reading).
  final List<int> weekdayOccurrences;

  int secondsOn(DayKey d) => _perDay[_dayNumber(d)] ?? 0;

  /// Average active seconds on a weekday (0 = Monday), over every such day since the first reading day.
  double weekdayAverageSeconds(int i) => weekdayOccurrences[i] == 0
      ? 0
      : weekdaySeconds[i] / weekdayOccurrences[i];

  /// The [count] days ending today, oldest first.
  List<DayBucket> lastDays(int count) => [
    for (var i = count - 1; i >= 0; i--)
      DayBucket(today.addDays(-i), secondsOn(today.addDays(-i))),
  ];

  /// The [count] calendar months ending with this month, oldest first.
  List<MonthBucket> lastMonths(int count) {
    final out = <MonthBucket>[];
    final base = today.year * 12 + (today.month - 1);
    for (var i = count - 1; i >= 0; i--) {
      final k = base - i;
      out.add(MonthBucket(k ~/ 12, k % 12 + 1, _perMonth[k] ?? 0));
    }
    return out;
  }

  /// Pages per hour per week for the last [weeks] weeks ending with this one, oldest first.
  List<PacePoint> paceTrend(int weeks) {
    final out = <PacePoint>[];
    for (var i = weeks - 1; i >= 0; i--) {
      final m = today.monday.addDays(-7 * i);
      final wc = _weekChars[_dayNumber(m)] ?? 0;
      final ws = _weekSeconds[_dayNumber(m)] ?? 0;
      out.add(
        PacePoint(
          m,
          wc == 0 || ws == 0 ? null : (wc / standardPageChars) / (ws / 3600),
          ws,
        ),
      );
    }
    return out;
  }

  /// Days (any year) on which at least [seconds] were read.
  Iterable<DayKey> daysMeeting(int seconds) => [
    for (final e in _perDay.entries)
      if (e.value >= seconds) _dayKey(e.key),
  ];

  /// The hour of day (0..23) with most reading; null without reading.
  int? get busiestHour {
    var best = -1;
    var top = 0.0;
    for (var h = 0; h < 24; h++) {
      if (hourSeconds[h] > top) {
        top = hourSeconds[h];
        best = h;
      }
    }
    return best < 0 ? null : best;
  }
}

const _msPerDay = 86400000;
const _msPerHour = 3600000;

/// Days since 1970-01-01 of a calendar date (proleptic Gregorian).
int _dayNumber(DayKey d) {
  final y = d.month <= 2 ? d.year - 1 : d.year;
  final era = (y >= 0 ? y : y - 399) ~/ 400;
  final yoe = y - era * 400;
  final doy = (153 * (d.month + (d.month > 2 ? -3 : 9)) + 2) ~/ 5 + d.day - 1;
  final doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
  return era * 146097 + doe - 719468;
}

/// The calendar date of a day number.
DayKey _dayKey(int z0) {
  final z = z0 + 719468;
  final era = (z >= 0 ? z : z - 146096) ~/ 146097;
  final doe = z - era * 146097;
  final yoe = (doe - doe ~/ 1460 + doe ~/ 36524 - doe ~/ 146096) ~/ 365;
  final doy = doe - (365 * yoe + yoe ~/ 4 - yoe ~/ 100);
  final mp = (5 * doy + 2) ~/ 153;
  final d = doy - (153 * mp + 2) ~/ 5 + 1;
  final m = mp < 10 ? mp + 3 : mp - 9;
  return DayKey(yoe + era * 400 + (m <= 2 ? 1 : 0), m, d);
}

/// One pass over [sessions] (tombstones skipped). [now] is local time; a session's day and hours are those of
/// its `startedAt` in the viewer's time zone. Cost is O(n) plus the hours a session spans; dates are plain
/// integer arithmetic on the local clock time, so there is no per-field time-zone lookup.
StatsDetail aggregateSessions({
  required Iterable<ReadingSession> sessions,
  required DateTime now,
}) {
  final today = DayKey.of(now);
  final perDay = <int, int>{};
  final perMonth = <int, int>{};
  final weekChars = <int, int>{};
  final weekSeconds = <int, int>{};
  final hours = List<double>.filled(24, 0);
  final weekday = List<int>.filled(7, 0);
  var total = 0, chars = 0, count = 0, longest = 0;
  int? firstDay;
  DateTime? firstAt, lastAt;
  // A time-zone offset lookup costs microseconds and changes only a few times a year: look it up at both ends
  // of each week; where they agree the whole week has that offset, otherwise (a clock change that week) look up
  // per session.
  final weekOffsets = <int, int?>{};
  int offsetAt(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms).timeZoneOffset.inMilliseconds;

  for (final s in sessions) {
    if (s.deleted) continue;
    final utcMs = s.startedAt.millisecondsSinceEpoch;
    final wk = utcMs ~/ (7 * _msPerDay);
    final cached = weekOffsets.containsKey(wk)
        ? weekOffsets[wk]
        : weekOffsets[wk] = () {
            final a = offsetAt(wk * 7 * _msPerDay);
            return a == offsetAt((wk + 1) * 7 * _msPerDay - 1) ? a : null;
          }();
    final offMs = cached ?? offsetAt(utcMs);
    final local = utcMs + offMs;
    final day =
        local ~/ _msPerDay - (local < 0 && local % _msPerDay != 0 ? 1 : 0);
    final a = s.activeSeconds;
    count++;
    total += a;
    chars += s.charsRead;
    if (a > longest) longest = a;
    perDay[day] = (perDay[day] ?? 0) + a;
    final wd = (day + 3) % 7; // 1970-01-01 was a Thursday; 0 = Monday
    weekday[wd] += a;
    final mon = day - wd;
    weekChars[mon] = (weekChars[mon] ?? 0) + s.charsRead;
    weekSeconds[mon] = (weekSeconds[mon] ?? 0) + a;
    if (firstDay == null || day < firstDay) firstDay = day;
    if (firstAt == null || s.startedAt.isBefore(firstAt)) firstAt = s.startedAt;
    if (lastAt == null || s.endedAt.isAfter(lastAt)) lastAt = s.endedAt;
    _splitAcrossHours(
      local - day * _msPerDay,
      s.endedAt.millisecondsSinceEpoch - utcMs,
      a,
      hours,
    );
  }

  // Months need calendar dates: once per distinct day, not per session.
  for (final e in perDay.entries) {
    final d = _dayKey(e.key);
    final mk = d.year * 12 + (d.month - 1);
    perMonth[mk] = (perMonth[mk] ?? 0) + e.value;
  }

  int? best;
  var bestSeconds = 0;
  for (final e in perDay.entries) {
    if (e.value > bestSeconds ||
        (e.value == bestSeconds && best != null && e.key < best)) {
      best = e.key;
      bestSeconds = e.value;
    }
  }

  final todayNo = _dayNumber(today);
  final occurrences = List<int>.filled(7, 0);
  if (firstDay != null && firstDay <= todayNo) {
    final days = todayNo - firstDay + 1;
    final full = days ~/ 7, rest = days % 7;
    final firstWd = (firstDay + 3) % 7;
    for (var i = 0; i < 7; i++) {
      // The `rest` days starting at the first day's weekday get one more.
      final offset = (i - firstWd) % 7;
      occurrences[i] = full + (offset < rest ? 1 : 0);
    }
  }

  return StatsDetail._(
    today: today,
    records: count == 0
        ? Records.empty
        : Records(
            totalSeconds: total,
            totalChars: chars,
            sessions: count,
            longestSessionSeconds: longest,
            bestDay: best == null ? null : _dayKey(best),
            bestDaySeconds: bestSeconds,
            activeDays: perDay.length,
            firstReadAt: firstAt?.toLocal(),
            lastReadAt: lastAt?.toLocal(),
          ),
    perDay: perDay,
    perMonth: perMonth,
    weekChars: weekChars,
    weekSeconds: weekSeconds,
    hourSeconds: hours,
    weekdaySeconds: weekday,
    weekdayOccurrences: occurrences,
  );
}

/// Adds [active] seconds to [hours] in proportion to the wall time of a session that began [startMs] after local
/// midnight and lasted [wallMs]. A span of a day or more (or an end before the start) counts wholly in the start
/// hour.
void _splitAcrossHours(
  int startMs,
  int wallMs,
  int active,
  List<double> hours,
) {
  if (active <= 0) return;
  final wall = wallMs ~/ 1000;
  final startHour = startMs ~/ _msPerHour;
  if (wall <= 0 || wall >= 24 * 3600) {
    hours[startHour] += active;
    return;
  }
  var h = startHour;
  var into = (startMs % _msPerHour) ~/ 1000;
  var left = wall;
  while (left > 0) {
    final seg = (3600 - into) < left ? 3600 - into : left;
    hours[h % 24] += active * seg / wall;
    h++;
    into = 0;
    left -= seg;
  }
}

/// When a finished book counts on the timeline: the last time its progress moved ([lastReadAt]), else the day it was
/// added; null while [percent] is under the finished mark. A book read on past 98 % moves its date later.
DateTime? finishedAt({
  required double? percent,
  required DateTime? lastReadAt,
  required DateTime addedAt,
}) {
  if (percent == null || percent < finishedPercent) return null;
  return (lastReadAt ?? addedAt).toLocal();
}

/// Books finished in one calendar month.
final class MonthCount {
  const MonthCount(this.year, this.month, this.count);
  final int year, month, count;
}

/// The [months] calendar months ending with [now]'s month, oldest first, each with the number of [finished] dates
/// (local time) inside it.
List<MonthCount> finishedPerMonth(
  Iterable<DateTime> finished,
  DateTime now,
  int months,
) {
  final counts = <int, int>{};
  for (final d in finished) {
    final k = d.year * 12 + (d.month - 1);
    counts[k] = (counts[k] ?? 0) + 1;
  }
  final base = now.year * 12 + (now.month - 1);
  return [
    for (var i = months - 1; i >= 0; i--)
      MonthCount((base - i) ~/ 12, (base - i) % 12 + 1, counts[base - i] ?? 0),
  ];
}

/// Active time per book over the sessions whose local start day is within [from]..[to] (both inclusive; open ended
/// when null), longest first, ties by id. Every book is returned (the Stats page shows the top eight or all).
List<BookTime> timePerBook(
  Iterable<ReadingSession> sessions, {
  DayKey? from,
  DayKey? to,
}) {
  final per = <String, int>{};
  for (final s in sessions) {
    if (s.deleted || s.activeSeconds <= 0) continue;
    if (from != null || to != null) {
      final d = DayKey.of(s.startedAt.toLocal());
      if (from != null && d < from) continue;
      if (to != null && d > to) continue;
    }
    per[s.bookId] = (per[s.bookId] ?? 0) + s.activeSeconds;
  }
  return [
    for (final e in per.entries)
      BookTime(bookId: e.key, activeSeconds: e.value),
  ]..sort((a, b) {
    final c = b.activeSeconds.compareTo(a.activeSeconds);
    return c != 0 ? c : a.bookId.compareTo(b.bookId);
  });
}
