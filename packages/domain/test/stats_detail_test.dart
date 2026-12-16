import 'package:domain/domain.dart';
import 'package:test/test.dart';

var n = 0;
ReadingSession s(
  DateTime start, {
  String book = 'a',
  int minutes = 10,
  int? active,
  int chars = 0,
  bool deleted = false,
}) => ReadingSession(
  id: 'x${n++}',
  bookId: book,
  deviceId: 'd',
  startedAt: start,
  endedAt: start.add(Duration(minutes: minutes)),
  activeSeconds: active ?? minutes * 60,
  charsRead: chars,
  deleted: deleted,
);

StatsDetail agg(List<ReadingSession> ss, DateTime now) =>
    aggregateSessions(sessions: ss, now: now);

void main() {
  finishedTests();
  timePerBookTests();
  // Wednesday 2026-12-16.
  final now = DateTime(2026, 12, 16, 20);

  group('empty and tombstones', () {
    test('no sessions', () {
      final a = agg([], now);
      expect(a.records.sessions, 0);
      expect(a.records.bestDay, isNull);
      expect(a.records.wordsPerMinute, isNull);
      expect(a.busiestHour, isNull);
      expect(a.lastDays(7).every((b) => b.activeSeconds == 0), isTrue);
      expect(a.paceTrend(4).every((p) => p.pagesPerHour == null), isTrue);
      expect(a.weekdayAverageSeconds(0), 0);
    });

    test('deleted sessions are ignored everywhere', () {
      final a = agg([s(DateTime(2026, 12, 16, 9), deleted: true)], now);
      expect(a.records.sessions, 0);
      expect(a.secondsOn(DayKey(2026, 12, 16)), 0);
    });
  });

  group('days, months', () {
    test('lastDays is oldest first and ends today', () {
      final a = agg([
        s(DateTime(2026, 12, 16, 9), minutes: 30),
        s(DateTime(2026, 12, 14, 9), minutes: 5),
        s(DateTime(2026, 12, 14, 22), minutes: 5),
      ], now);
      final days = a.lastDays(7);
      expect(days.length, 7);
      expect(days.first.day, DayKey(2026, 12, 10));
      expect(days.last.day, DayKey(2026, 12, 16));
      expect(days.last.activeSeconds, 1800);
      expect(days[4].activeSeconds, 600);
      expect(days[5].activeSeconds, 0);
    });

    test('lastDays crosses a month and year end', () {
      final a = agg([
        s(DateTime(2026, 12, 31, 9), minutes: 5),
      ], DateTime(2027, 1, 2, 9));
      final days = a.lastDays(4);
      expect(days.map((b) => b.day.toString()), [
        '2026-12-30',
        '2026-12-31',
        '2027-01-01',
        '2027-01-02',
      ]);
      expect(days[1].activeSeconds, 300);
    });

    test('lastMonths gives 12 months across a year change', () {
      final a = agg([
        s(DateTime(2026, 12, 1, 9), minutes: 10),
        s(DateTime(2026, 1, 31, 23), minutes: 20),
        s(DateTime(2025, 12, 5, 9), minutes: 30),
        s(DateTime(2025, 11, 5, 9), minutes: 40),
      ], now);
      final m = a.lastMonths(12);
      expect(m.length, 12);
      expect((m.first.year, m.first.month), (2026, 1));
      expect((m.last.year, m.last.month), (2026, 12));
      expect(m.first.activeSeconds, 1200);
      expect(m.last.activeSeconds, 600);
      // November 2025 is outside the 12 months, December 2025 too.
      expect(m.fold<int>(0, (t, b) => t + b.activeSeconds), 1800);
      final m13 = a.lastMonths(14);
      expect((m13.first.year, m13.first.month), (2025, 11));
      expect(m13.first.activeSeconds, 2400);
      expect(m13[1].activeSeconds, 1800);
    });

    test('a session belongs to the day it started', () {
      final a = agg([s(DateTime(2026, 12, 15, 23, 50), minutes: 20)], now);
      expect(a.secondsOn(DayKey(2026, 12, 15)), 1200);
      expect(a.secondsOn(DayKey(2026, 12, 16)), 0);
    });

    test('days across a daylight-saving change stay one apart', () {
      // 2026-03-29 (Europe) and 2026-03-08 (US) are 23-hour days: the day keys still step by one.
      for (final day in [DateTime(2026, 3, 8, 12), DateTime(2026, 3, 29, 12)]) {
        final a = agg([s(day, minutes: 10)], day.add(const Duration(days: 2)));
        final days = a.lastDays(5);
        for (var i = 1; i < days.length; i++) {
          expect(days[i].day, days[i - 1].day.addDays(1));
        }
        expect(days.where((b) => b.activeSeconds > 0).length, 1);
      }
    });
  });

  group('hours and weekdays', () {
    test('a session inside one hour', () {
      final a = agg([s(DateTime(2026, 12, 16, 21, 5), minutes: 20)], now);
      expect(a.hourSeconds[21], 1200);
      expect(a.busiestHour, 21);
    });

    test('a session spanning two hours splits by wall time', () {
      final a = agg([s(DateTime(2026, 12, 16, 10, 50), minutes: 20)], now);
      expect(a.hourSeconds[10], closeTo(600, 1e-9));
      expect(a.hourSeconds[11], closeTo(600, 1e-9));
    });

    test('active time shorter than the wall span is scaled', () {
      // 40 wall minutes (10:40..11:20), 20 min active: half in each hour.
      final a = agg([
        s(DateTime(2026, 12, 16, 10, 40), minutes: 40, active: 1200),
      ], now);
      expect(a.hourSeconds[10], closeTo(600, 1e-9));
      expect(a.hourSeconds[11], closeTo(600, 1e-9));
    });

    test('midnight: the day is the start day, hours still split', () {
      final a = agg([s(DateTime(2026, 12, 15, 23, 50), minutes: 20)], now);
      expect(a.hourSeconds[23], closeTo(600, 1e-9));
      expect(a.hourSeconds[0], closeTo(600, 1e-9));
      expect(a.secondsOn(DayKey(2026, 12, 15)), 1200);
    });

    test('hour totals equal the active total', () {
      final ss = [
        for (var i = 0; i < 40; i++)
          s(
            DateTime(2026, 12, 1 + i % 15, i % 24, (i * 7) % 60),
            minutes: 5 + i % 50,
          ),
      ];
      final a = agg(ss, now);
      expect(
        a.hourSeconds.fold<double>(0, (t, v) => t + v),
        closeTo(a.records.totalSeconds, 1e-6),
      );
    });

    test('a span of a day or more, or an end before the start, counts in the start hour', () {
      final long = ReadingSession(
        id: 'l',
        bookId: 'a',
        deviceId: 'd',
        startedAt: DateTime(2026, 12, 10, 8, 30),
        endedAt: DateTime(2026, 12, 12, 8, 30),
        activeSeconds: 600,
        charsRead: 0,
      );
      final back = ReadingSession(
        id: 'b',
        bookId: 'a',
        deviceId: 'd',
        startedAt: DateTime(2026, 12, 10, 9, 30),
        endedAt: DateTime(2026, 12, 10, 9, 0),
        activeSeconds: 300,
        charsRead: 0,
      );
      final a = agg([long, back], now);
      expect(a.hourSeconds[8], 600);
      expect(a.hourSeconds[9], 300);
    });

    test('weekdays: Monday is index 0, averages count each such day', () {
      // First reading day is Mon 2026-12-07; today is Wed 2026-12-16: 10 days.
      // Mon 7, Tue 8, Wed 9 ... Wed 16: Mon x2 (7,14), Tue x2 (8,15), Wed x2 (9,16), Thu..Sun x1.
      final a = agg([
        s(DateTime(2026, 12, 7, 9), minutes: 10),
        s(DateTime(2026, 12, 14, 9), minutes: 20),
        s(DateTime(2026, 12, 13, 9), minutes: 60),
      ], now);
      expect(a.weekdaySeconds[0], 1800);
      expect(a.weekdaySeconds[6], 3600);
      expect(a.weekdayOccurrences, [2, 2, 2, 1, 1, 1, 1]);
      expect(a.weekdayAverageSeconds(0), 900);
      expect(a.weekdayAverageSeconds(6), 3600);
    });

    test('weekday occurrences with a later first day', () {
      // Sunday 2026-12-13 .. Wednesday 2026-12-16: Sun, Mon, Tue, Wed once each.
      final a = agg([s(DateTime(2026, 12, 13, 9))], now);
      expect(a.weekdayOccurrences, [1, 1, 1, 0, 0, 0, 1]);
    });
  });

  group('records', () {
    test('totals, words, pages, best day, longest', () {
      final a = agg([
        s(DateTime(2026, 12, 16, 9), minutes: 30, chars: 9000),
        s(DateTime(2026, 12, 16, 19), minutes: 15, chars: 3000),
        s(DateTime(2026, 12, 15, 9), minutes: 20, chars: 1200),
      ], now);
      final r = a.records;
      expect(r.sessions, 3);
      expect(r.totalSeconds, 65 * 60);
      expect(r.totalChars, 13200);
      expect(r.words, 2200);
      expect(r.pages, 8);
      expect(r.averageSessionSeconds, 1300);
      expect(r.longestSessionSeconds, 1800);
      expect(r.bestDay, DayKey(2026, 12, 16));
      expect(r.bestDaySeconds, 2700);
      expect(r.activeDays, 2);
      expect(r.wordsPerMinute, closeTo(2200 / 65, 1e-9));
    });

    test('first and last read', () {
      final a = agg([
        s(DateTime(2026, 12, 16, 9), minutes: 30),
        s(DateTime(2026, 11, 2, 21, 15), minutes: 10),
        s(DateTime(2026, 12, 1, 7), minutes: 5),
      ], now);
      expect(a.records.firstReadAt, DateTime(2026, 11, 2, 21, 15));
      expect(a.records.lastReadAt, DateTime(2026, 12, 16, 9, 30));
      expect(agg([], now).records.firstReadAt, isNull);
    });

    test('best day ties go to the earlier day', () {
      final a = agg([
        s(DateTime(2026, 12, 16, 9), minutes: 10),
        s(DateTime(2026, 12, 3, 9), minutes: 10),
      ], now);
      expect(a.records.bestDay, DayKey(2026, 12, 3));
    });

    test('daysMeeting finds goal days', () {
      final a = agg([
        s(DateTime(2026, 12, 16, 9), minutes: 25),
        s(DateTime(2026, 12, 15, 9), minutes: 10),
        s(DateTime(2026, 12, 15, 20), minutes: 10),
        s(DateTime(2026, 12, 14, 9), minutes: 19),
      ], now);
      expect(a.daysMeeting(20 * 60).toSet(), {
        DayKey(2026, 12, 16),
        DayKey(2026, 12, 15),
      });
    });
  });

  group('pace trend', () {
    test('weeks start on Monday, gaps are null, last is this week', () {
      // This week's Monday is 2026-12-14.
      final a = agg([
        s(
          DateTime(2026, 12, 14, 9),
          minutes: 30,
          chars: 15000,
        ), // 10 pages / 0.5 h = 20
        s(
          DateTime(2026, 12, 13, 9),
          minutes: 60,
          chars: 7500,
        ), // Sunday: previous week, 5 pages / 1 h
        s(
          DateTime(2026, 11, 30, 9),
          minutes: 60,
          chars: 0,
        ), // reading without progress: null pace
      ], now);
      final p = a.paceTrend(4);
      expect(p.length, 4);
      expect(p.last.monday, DayKey(2026, 12, 14));
      expect(p.last.pagesPerHour, closeTo(20, 1e-9));
      expect(p[2].monday, DayKey(2026, 12, 7));
      // Sunday the 13th belongs to the week of Monday the 7th.
      expect(p[2].pagesPerHour, closeTo(5, 1e-9));
      expect(p[2].activeSeconds, 3600);
      expect(p[1].monday, DayKey(2026, 11, 30));
      // Reading without progress has no pace.
      expect(p[1].pagesPerHour, isNull);
      expect(p[1].activeSeconds, 3600);
    });

    test('Sunday belongs to the week that began on the Monday before', () {
      final a = agg([
        s(DateTime(2026, 12, 13, 9), minutes: 60, chars: 7500),
      ], now);
      final week = a.paceTrend(2).first;
      expect(week.monday, DayKey(2026, 12, 7));
      expect(week.pagesPerHour, closeTo(5, 1e-9));
    });
  });

  test('days agree with the heatmap of computeStats', () {
    final base = DateTime(2026, 12, 16, 12);
    final ss = [
      for (var i = 0; i < 600; i++)
        s(
          base.subtract(
            Duration(days: i % 120, hours: (i * 7) % 24, minutes: i % 60),
          ),
          minutes: 3 + i % 40,
          chars: 1000,
        ),
    ];
    final a = agg(ss, base);
    final heat = computeStats(
      sessions: ss,
      finishedPercents: const [],
      now: base,
    ).heatmap;
    for (final h in heat) {
      expect(a.secondsOn(h.day), h.activeSeconds, reason: '${h.day}');
    }
    // Months add up to the same total.
    expect(
      a.lastMonths(12).fold<int>(0, (t, m) => t + m.activeSeconds),
      a.records.totalSeconds,
    );
  });

  test('20,000 sessions aggregate in under 20 ms', () {
    final base = DateTime(2026, 12, 16, 12);
    final ss = [
      for (var i = 0; i < 20000; i++)
        s(
          base.subtract(
            Duration(days: i % 700, hours: i % 23, minutes: i % 59),
          ),
          book: 'b${i % 300}',
          minutes: 3 + i % 55,
          chars: 800 + (i % 40) * 150,
        ),
    ];
    // Warm up the JIT, then take the best of several runs.
    for (var i = 0; i < 3; i++) {
      agg(ss, base);
    }
    var best = 1 << 30;
    for (var i = 0; i < 7; i++) {
      final sw = Stopwatch()..start();
      final a = agg(ss, base);
      sw.stop();
      expect(a.records.sessions, 20000);
      if (sw.elapsedMicroseconds < best) best = sw.elapsedMicroseconds;
    }
    // ignore: avoid_print
    print('aggregateSessions 20k: ${best / 1000} ms');
    expect(best, lessThan(20000));
  });
}

void finishedTests() {
  group('finished books', () {
    final added = DateTime(2026, 1, 1);
    test('under the finished mark: not finished', () {
      expect(
        finishedAt(
          percent: 0.97,
          lastReadAt: DateTime(2026, 5),
          addedAt: added,
        ),
        isNull,
      );
      expect(
        finishedAt(percent: null, lastReadAt: null, addedAt: added),
        isNull,
      );
    });

    test('the date is the last progress, else the day it was added', () {
      expect(
        finishedAt(
          percent: 0.98,
          lastReadAt: DateTime(2026, 5, 3, 21),
          addedAt: added,
        ),
        DateTime(2026, 5, 3, 21),
      );
      expect(finishedAt(percent: 1, lastReadAt: null, addedAt: added), added);
    });

    test('per month, oldest first, across a year end', () {
      final m = finishedPerMonth(
        [
          DateTime(2026, 12, 2),
          DateTime(2026, 12, 30),
          DateTime(2026, 1, 15),
          DateTime(2025, 12, 31),
          DateTime(2025, 11, 1), // outside
        ],
        DateTime(2026, 12, 16),
        13,
      );
      expect(m.length, 13);
      expect((m.first.year, m.first.month), (2025, 12));
      expect(m.first.count, 1);
      expect(m[1].count, 1); // Jan 2026
      expect(m.last.count, 2);
      expect(m.fold<int>(0, (t, c) => t + c.count), 4);
    });
  });
}

void timePerBookTests() {
  group('timePerBook', () {
    ReadingSession x(
      DateTime d,
      String book,
      int minutes, {
      bool deleted = false,
    }) => s(d, book: book, minutes: minutes, deleted: deleted);
    final list = [
      x(DateTime(2026, 12, 15, 9), 'a', 30),
      x(DateTime(2026, 12, 1, 9), 'b', 45),
      x(DateTime(2026, 6, 1, 9), 'b', 90),
      x(DateTime(2026, 6, 2, 9), 'c', 135),
      x(DateTime(2026, 12, 2, 9), 'd', 10, deleted: true),
    ];

    test('all time: longest first, tombstones ignored', () {
      final t = timePerBook(list);
      expect(t.map((b) => b.bookId), ['b', 'c', 'a']); // b and c tie: by id
      expect(t.map((b) => b.activeSeconds), [135 * 60, 135 * 60, 30 * 60]);
    });

    test('a range includes both end days and drops the rest', () {
      final t = timePerBook(
        list,
        from: DayKey(2026, 12, 1),
        to: DayKey(2026, 12, 31),
      );
      expect(t.map((b) => (b.bookId, b.activeSeconds)), [
        ('b', 2700),
        ('a', 1800),
      ]);
      final only = timePerBook(list, from: DayKey(2026, 12, 15));
      expect(only.single.bookId, 'a');
    });

    test('every book comes back, not just eight', () {
      final many = [
        for (var i = 0; i < 12; i++)
          x(DateTime(2026, 12, 1 + i, 9), 'k$i', 5 + i),
      ];
      expect(timePerBook(many).length, 12);
    });
  });
}
