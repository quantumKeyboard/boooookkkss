import 'package:domain/domain.dart';
import 'package:test/test.dart';

var n = 0;
ReadingSession s(
  DateTime start, {
  String book = 'a',
  int minutes = 10,
  int chars = 0,
  bool deleted = false,
}) => ReadingSession(
  id: 's${n++}',
  bookId: book,
  deviceId: 'd',
  startedAt: start,
  endedAt: start.add(Duration(minutes: minutes)),
  activeSeconds: minutes * 60,
  charsRead: chars,
  deleted: deleted,
);

/// Local noon of a date, so no time zone moves it to another day.
DateTime d(int y, int m, int day, [int hour = 12]) => DateTime(y, m, day, hour);

StatsSummary stats(
  List<ReadingSession> ss,
  DateTime now, {
  List<double> p = const [],
}) => computeStats(sessions: ss, finishedPercents: p, now: now);

void main() {
  group('DayKey', () {
    test('addDays crosses month, year and leap day', () {
      expect(const DayKey(2026, 12, 31).addDays(1), const DayKey(2027, 1, 1));
      expect(const DayKey(2028, 2, 28).addDays(1), const DayKey(2028, 2, 29));
      expect(const DayKey(2026, 3, 1).addDays(-1), const DayKey(2026, 2, 28));
    });
    test('weekday and monday', () {
      expect(const DayKey(2026, 12, 15).weekday, DateTime.tuesday);
      expect(const DayKey(2026, 12, 15).monday, const DayKey(2026, 12, 14));
      expect(
        const DayKey(2026, 12, 20).monday,
        const DayKey(2026, 12, 14),
      ); // Sunday
      expect(const DayKey(2026, 12, 14).monday, const DayKey(2026, 12, 14));
    });
    test('compare and toString', () {
      expect(const DayKey(2026, 1, 2) < const DayKey(2026, 2, 1), isTrue);
      expect(const DayKey(2026, 1, 2).toString(), '2026-01-02');
    });
  });

  group('streak', () {
    final now = d(2026, 12, 15, 9);
    test('empty', () {
      final r = stats([], now);
      expect(r.currentStreak, 0);
      expect(r.longestStreak, 0);
      expect(r.pagesPerHour, isNull);
      expect(r.timePerBook, isEmpty);
    });
    test('today counts at 5 minutes, not at 4:59', () {
      expect(stats([s(d(2026, 12, 15), minutes: 5)], now).currentStreak, 1);
      final under = s(d(2026, 12, 15), minutes: 5).copyWith(activeSeconds: 299);
      expect(stats([under], now).currentStreak, 0);
    });
    test('today not yet read: counted back from yesterday', () {
      final r = stats([s(d(2026, 12, 14)), s(d(2026, 12, 13))], now);
      expect(r.currentStreak, 2);
    });
    test('a missed day breaks it; longest keeps the best run', () {
      final r = stats([
        for (final day in [15, 14, 12, 11, 10, 9]) s(d(2026, 12, day)),
      ], now);
      expect(r.currentStreak, 2);
      expect(r.longestStreak, 4);
    });
    test('across a month and a year end', () {
      final r = stats([
        for (final dt in [d(2026, 12, 30), d(2026, 12, 31), d(2027, 1, 1)])
          s(dt),
      ], d(2027, 1, 1, 20));
      expect(r.currentStreak, 3);
    });
    test('across the daylight-saving change (31 Oct and 1 Nov, 25 Mar)', () {
      final r = stats([
        for (var i = 0; i < 10; i++) s(d(2026, 3, 20).add(Duration(days: i))),
      ], d(2026, 3, 29, 23));
      expect(r.currentStreak, 10);
    });
    test('two devices on one day add up to count', () {
      final a = s(d(2026, 12, 15), minutes: 3);
      final b = s(d(2026, 12, 15, 20), minutes: 3);
      expect(stats([a, b], now).currentStreak, 1);
    });
    test('deleted sessions are ignored', () {
      expect(stats([s(d(2026, 12, 15), deleted: true)], now).currentStreak, 0);
    });
  });

  group('week, finished, pages per hour', () {
    test('the week starts on Monday', () {
      final sessions = [
        s(d(2026, 12, 13), minutes: 40), // Sunday before: not this week
        s(d(2026, 12, 14), minutes: 20), // Monday
        s(d(2026, 12, 15), minutes: 30),
      ];
      final r = stats(sessions, d(2026, 12, 15, 22));
      expect(r.timeThisWeek, const Duration(minutes: 50));
      // On a Sunday the whole week counts.
      expect(
        stats(sessions, d(2026, 12, 20)).timeThisWeek,
        const Duration(minutes: 50),
      );
      // On Monday only Monday counts.
      expect(
        stats(sessions, d(2026, 12, 14, 1)).timeThisWeek,
        const Duration(minutes: 20),
      );
    });
    test('books finished at 98 percent', () {
      expect(
        stats([], d(2026, 12, 15), p: [0.97, 0.98, 1.0, 0.0]).booksFinished,
        2,
      );
    });
    test('pages per hour over the last 30 days', () {
      final now = d(2026, 12, 15);
      final r = stats([
        s(d(2026, 12, 15), minutes: 60, chars: 30000), // 20 pages in 1 h
        s(d(2026, 11, 16), minutes: 60, chars: 15000), // day 29 back: in
        s(d(2026, 11, 15), minutes: 60, chars: 900000), // day 30 back: out
      ], now);
      expect(r.pagesPerHour, closeTo(15, 1e-9)); // 45000/1500 = 30 pages in 2 h
    });
    test('null when nothing was measured', () {
      expect(
        stats([s(d(2026, 12, 15), chars: 0)], d(2026, 12, 15)).pagesPerHour,
        isNull,
      );
    });
  });

  group('heatmap', () {
    test('53 weeks from a Monday to today, with levels at the edges', () {
      final now = d(2026, 12, 15);
      final r = stats([
        s(
          d(2026, 12, 15),
          minutes: 14,
          book: 'a',
        ).copyWith(activeSeconds: 14 * 60 + 59),
        s(d(2026, 12, 14), minutes: 15),
        s(d(2026, 12, 13), minutes: 29).copyWith(activeSeconds: 29 * 60 + 59),
        s(d(2026, 12, 12), minutes: 30),
        s(d(2026, 12, 11), minutes: 60),
      ], now);
      expect(r.heatmap.first.day.weekday, DateTime.monday);
      expect(r.heatmap.first.day, const DayKey(2026, 12, 14).addDays(-52 * 7));
      expect(r.heatmap.last.day, const DayKey(2026, 12, 15));
      expect(r.heatmap.length, 52 * 7 + 2);
      int level(int day) =>
          r.heatmap.firstWhere((h) => h.day == DayKey(2026, 12, day)).level;
      expect(level(15), 1);
      expect(level(14), 2);
      expect(level(13), 2);
      expect(level(12), 3);
      expect(level(11), 4);
      expect(level(10), 0);
    });
    test('heatmapLevel', () {
      expect(
        [0, 1, 899, 900, 1799, 1800, 3599, 3600, 99999].map(heatmapLevel),
        [0, 1, 1, 2, 2, 3, 3, 4, 4],
      );
    });
  });

  group('time per book', () {
    test('top 8 by time, longest first, all devices and days', () {
      final ss = [
        for (var i = 0; i < 10; i++)
          s(d(2026, 1, 1 + i), book: 'b$i', minutes: 10 + i),
        s(d(2026, 6, 1), book: 'b0', minutes: 100),
      ];
      final r = stats(ss, d(2026, 12, 15));
      expect(r.timePerBook.length, 8);
      expect(r.timePerBook.first.bookId, 'b0'); // 110 min
      expect(r.timePerBook.first.activeSeconds, 110 * 60);
      expect(r.timePerBook[1].bookId, 'b9');
      expect(r.timePerBook.map((b) => b.bookId), isNot(contains('b1')));
    });
  });
}
