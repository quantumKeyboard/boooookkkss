import 'package:boooookkkss/features/reader/reader_providers.dart'
    show bookProgressProvider;
import 'package:boooookkkss/features/stats/book_stats_screen.dart';
import 'package:boooookkkss/features/stats/finished_panel.dart';
import 'package:boooookkkss/features/stats/pace_panel.dart';
import 'package:boooookkkss/features/stats/reading_time_panel.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_format.dart'
    show formatCount, formatPace, partOfDay;
import 'package:boooookkkss/features/stats/sessions_sheet.dart' show dayTitle;
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/stats/time_per_book_panel.dart';
import 'package:boooookkkss/features/stats/stats_screen.dart';
import 'package:boooookkkss/features/stats/time_of_day_panel.dart';
import 'package:design_system/design_system.dart'
    show CoverCard, GradientProgressBar, HeatmapGrid;
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';

final now = DateTime(2026, 12, 15, 21);

ReadingSession s(
  int id,
  DateTime day, {
  int minutes = 30,
  int chars = 0,
  String book = 'b1',
}) => ReadingSession(
  id: 's$id',
  bookId: book,
  deviceId: 'd',
  startedAt: day,
  endedAt: day.add(Duration(minutes: minutes)),
  activeSeconds: minutes * 60,
  charsRead: chars,
);

/// A week of reading: Mon 14 and Tue 15 this week, plus a three-day run before.
final sessions = [
  s(1, DateTime(2026, 12, 15, 20), minutes: 40, chars: 36000),
  s(2, DateTime(2026, 12, 14, 20), minutes: 20, chars: 12000),
  s(3, DateTime(2026, 12, 13, 20), minutes: 10),
  s(4, DateTime(2026, 12, 12, 20), minutes: 10),
  s(5, DateTime(2026, 12, 11, 20), minutes: 10),
  s(6, DateTime(2026, 12, 8, 20), minutes: 10),
  s(7, DateTime(2026, 12, 7, 20), minutes: 10),
];

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<void> pump(
    WidgetTester tester, {
    List<ReadingSession> list = const [],
    List<double> finished = const [],
    Size size = phoneSize,
    TargetPlatform platform = TargetPlatform.android,
    List<LibraryEntry> entries = const [],
  }) => pumpLibrary(
    tester,
    size: size,
    platform: platform,
    location: '/stats',
    overrides: libraryOverrides(
      entries: entries,
      extra: [
        clockProvider.overrideWithValue(() => now),
        timePerBookProvider.overrideWith((ref, range) {
          final t = DayKey.of(now);
          return timePerBook(
            list,
            from: switch (range) {
              BookRange.month => DayKey(t.year, t.month, 1),
              BookRange.year => DayKey(t.year, 1, 1),
              BookRange.all => null,
            },
          );
        }),
        daySessionsProvider.overrideWith(
          (ref, day) => [
            for (final x in list)
              if (DayKey.of(x.startedAt) == day) x,
          ],
        ),
        bookStatsDetailProvider.overrideWith(
          (ref, id) => aggregateSessions(
            sessions: [
              for (final x in list)
                if (x.bookId == id) x,
            ],
            now: now,
          ),
        ),
        bookProgressProvider.overrideWith((ref, id) => Stream.value(null)),
        bookRemainingProvider.overrideWith((ref, id) => null),
        statsDetailProvider.overrideWith(
          (ref) => aggregateSessions(sessions: list, now: now),
        ),
        statsSummaryProvider.overrideWith(
          (ref) => computeStats(
            sessions: list,
            finishedPercents: finished,
            now: now,
          ),
        ),
      ],
    ),
  );

  String text(WidgetTester tester, Key tile) => tester
      .widgetList<Text>(
        find.descendant(of: find.byKey(tile), matching: find.byType(Text)),
      )
      .map((t) => t.data)
      .join('|');

  testWidgets('the four tiles show the numbers of the sessions', (
    tester,
  ) async {
    await pump(tester, list: sessions, finished: [1.0, 0.99, 0.4]);
    expect(find.text('STATS'), findsOneWidget);
    // Streak: 14th and 15th plus 13, 12, 11 = 5 days; 7th and 8th make a run of 2 (longest = 5).
    expect(text(tester, StatsScreen.streakKey), '5|Day streak|Longest 5');
    expect(
      text(tester, StatsScreen.weekKey),
      '1 h|Time this week|Since Monday',
    );
    expect(text(tester, StatsScreen.finishedKey), '2|Books finished|All time');
    // 48,000 chars = 32 pages in 1 h 50 m of the last 30 days.
    expect(
      text(tester, StatsScreen.pagesKey).startsWith('17|Pages per hour'),
      isTrue,
    );
  });

  testWidgets('a new install: zeros and a dash', (tester) async {
    await pump(tester);
    expect(text(tester, StatsScreen.streakKey), '0|Day streak|Longest 0');
    expect(
      text(tester, StatsScreen.weekKey),
      '0 m|Time this week|Since Monday',
    );
    expect(text(tester, StatsScreen.finishedKey), '0|Books finished|All time');
    expect(text(tester, StatsScreen.pagesKey), '—|Pages per hour|Last 30 days');
  });

  testWidgets('two columns on a phone, four on a desktop', (tester) async {
    await pump(tester, list: sessions);
    Offset at(Key k) => tester.getTopLeft(find.byKey(k));
    expect(at(StatsScreen.weekKey).dy, at(StatsScreen.streakKey).dy);
    expect(
      at(StatsScreen.finishedKey).dy,
      greaterThan(at(StatsScreen.streakKey).dy),
    );
    final gap =
        at(StatsScreen.weekKey).dx -
        (at(StatsScreen.streakKey).dx +
            tester.getSize(find.byKey(StatsScreen.streakKey)).width);
    expect(gap, 16);

    await pump(
      tester,
      list: sessions,
      size: desktopSize,
      platform: TargetPlatform.windows,
    );
    final ys = {
      for (final k in [
        StatsScreen.streakKey,
        StatsScreen.weekKey,
        StatsScreen.finishedKey,
        StatsScreen.pagesKey,
      ])
        at(k).dy,
    };
    expect(ys.length, 1); // one row of four
    expect(
      tester.getSize(find.byKey(StatsScreen.pagesKey)).width,
      lessThanOrEqualTo(1080 / 4),
    );
  });

  final library = [
    entry('b1', 'Pride and Prejudice'),
    entry('b2', 'Emma'),
    entry('b3', 'Persuasion'),
  ];
  // Spread over books: b1 = 40 + 20 + 10 = 70 min, b2 = 60, b3 = 25.
  final spread = [
    ...sessions.take(2).map((x) => x),
    s(10, DateTime(2026, 12, 10, 20), minutes: 10),
    s(11, DateTime(2026, 11, 2, 9), minutes: 60, book: 'b2'),
    s(12, DateTime(2026, 6, 1, 9), minutes: 25, book: 'b3'),
  ];

  testWidgets('the heatmap tile counts days and the bars list books by time', (
    tester,
  ) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      size: const Size(412, 2600),
    );
    expect(find.text('LAST 12 MONTHS'), findsOneWidget);
    expect(find.text('5 days read'), findsOneWidget);
    expect(find.text('TIME PER BOOK'), findsOneWidget);
    final titles = ['Pride and Prejudice', 'Emma', 'Persuasion'];
    final y = [for (final t in titles) tester.getTopLeft(find.text(t)).dy];
    expect(y, [...y]..sort());
    Finder inBars(String t) => find.descendant(
      of: find.byKey(StatsScreen.timePerBookKey),
      matching: find.text(t),
    );
    expect(inBars('1 h 10 m'), findsOneWidget);
    expect(inBars('1 h'), findsOneWidget); // Emma
    expect(inBars('25 m'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(StatsScreen.timePerBookKey),
        matching: find.byType(GradientProgressBar),
      ),
      findsNWidgets(3),
    );
  });

  testWidgets('tapping a book in Time per book opens its stats page', (
    tester,
  ) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      size: const Size(412, 2600),
    );
    final bar = find.descendant(
      of: find.byKey(StatsScreen.timePerBookKey),
      matching: find.text('Emma'),
    );
    await tester.ensureVisible(bar);
    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.byType(BookStatsScreen), findsOneWidget);
    expect(find.text('Emma'), findsOneWidget);
    // Emma: one session of 60 minutes.
    expect(find.byKey(BookStatsScreen.timeKey), findsOneWidget);
    await tester.tap(find.byKey(BookStatsScreen.backKey));
    await tester.pumpAndSettle();
    expect(find.byType(BookStatsScreen), findsNothing);
    expect(find.byKey(StatsScreen.timePerBookKey), findsOneWidget);
  });

  testWidgets('a book that left the library is still listed', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: [library.first],
      size: const Size(412, 2600),
    );
    expect(find.text('Unknown book'), findsNWidgets(2));
  });

  testWidgets('the heatmap shows a cell tooltip on tap', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      size: const Size(412, 2600),
    );
    final grid = find.descendant(
      of: find.byType(HeatmapGrid),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null,
      ),
    );
    // The latest week is at the right edge: today (Tue) is column 52, row 1.
    final box = tester.getTopLeft(grid.first);
    final size = tester.getSize(grid.first);
    await tester.tapAt(box + Offset(size.width - 15 + 6, 20 + 15 + 6));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('heatmap.tooltip'))).data,
      'Dec 15 · 40 min',
    );
  });

  group('records (T744)', () {
    testWidgets('eight tiles from all sessions', (tester) async {
      await pump(
        tester,
        list: spread,
        entries: library,
        size: const Size(412, 2200),
      );
      expect(find.text('RECORDS'), findsOneWidget);
      // 155 min over 5 days, 48,000 chars = 8,000 words = 32 pages, 5 sessions.
      expect(
        text(tester, StatsScreen.totalKey),
        '2 h 35 m|Total time read|5 days',
      );
      expect(text(tester, StatsScreen.wordsKey), '8,000|Words read|About');
      expect(
        text(tester, StatsScreen.pagesReadKey),
        '32|Pages read|Standard pages',
      );
      expect(text(tester, StatsScreen.sessionsKey), '5|Sessions|All time');
      expect(
        text(tester, StatsScreen.averageKey),
        '31 m|Average session|Active time',
      );
      expect(
        text(tester, StatsScreen.longestKey),
        '1 h|Longest session|Active time',
      );
      expect(text(tester, StatsScreen.bestDayKey), '1 h|Best day|Nov 2, 2026');
      expect(
        text(tester, StatsScreen.speedKey),
        '52|Words per minute|All time',
      );
    });

    testWidgets('a new install shows no records', (tester) async {
      await pump(tester, size: const Size(412, 1800));
      expect(find.text('RECORDS'), findsNothing);
      expect(find.byKey(StatsScreen.totalKey), findsNothing);
    });

    test('counts are short', () {
      expect(formatCount(842), '842');
      expect(formatCount(1240), '1,240');
      expect(formatCount(12400), '12.4k');
      expect(formatCount(1250000), '1.3M');
    });
  });

  group('time per book range and show all (T750)', () {
    Finder inBars(String t) => find.descendant(
      of: find.byKey(StatsScreen.timePerBookKey),
      matching: find.text(t),
    );

    testWidgets('Month and Year narrow the list, All time brings it back', (
      tester,
    ) async {
      await pump(
        tester,
        list: spread,
        entries: library,
        size: const Size(412, 3000),
      );
      expect(inBars('Emma'), findsOneWidget);
      expect(inBars('Persuasion'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stats.bookrange.Month')));
      await tester.pump();
      // December: Pride and Prejudice (70 min) only.
      expect(find.text('This month'), findsOneWidget);
      expect(inBars('Pride and Prejudice'), findsOneWidget);
      expect(inBars('Emma'), findsNothing);
      await tester.tap(find.byKey(const Key('stats.bookrange.Year')));
      await tester.pump();
      expect(find.text('This year'), findsOneWidget);
      expect(inBars('Persuasion'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stats.bookrange.All time')));
      await tester.pump();
      expect(find.text('All time'), findsWidgets);
    });

    testWidgets('an empty period says so', (tester) async {
      await pump(
        tester,
        list: [s(1, DateTime(2025, 3, 1), minutes: 20)],
        entries: library,
        size: const Size(412, 3000),
      );
      await tester.tap(find.byKey(const Key('stats.bookrange.Month')));
      await tester.pump();
      expect(find.text('Nothing read in this period'), findsWidgets);
    });

    testWidgets('more than eight books: Show all, then Show top 8', (
      tester,
    ) async {
      final many = [
        for (var i = 0; i < 11; i++)
          s(100 + i, DateTime(2026, 12, 1 + i), minutes: 10 + i, book: 'k$i'),
      ];
      await pump(
        tester,
        list: many,
        entries: [for (var i = 0; i < 11; i++) entry('k$i', 'Book $i')],
        size: const Size(412, 3400),
      );
      Finder rows() => find.descendant(
        of: find.byKey(StatsScreen.timePerBookKey),
        matching: find.byType(GradientProgressBar),
      );
      expect(rows(), findsNWidgets(8));
      expect(find.text('Show all 11'), findsOneWidget);
      await tester.ensureVisible(find.byKey(TimePerBookPanel.toggleKey));
      await tester.tap(find.byKey(TimePerBookPanel.toggleKey));
      await tester.pump();
      expect(rows(), findsNWidgets(11));
      expect(find.text('Show top 8'), findsOneWidget);
      await tester.tap(find.byKey(TimePerBookPanel.toggleKey));
      await tester.pump();
      expect(rows(), findsNWidgets(8));
    });
  });

  group('heatmap drill-down (T750)', () {
    testWidgets('tapping a day lists its sessions with their books', (
      tester,
    ) async {
      await pump(
        tester,
        list: [
          s(1, DateTime(2026, 12, 15, 20), minutes: 40),
          s(2, DateTime(2026, 12, 15, 8), minutes: 15, book: 'b2'),
          s(3, DateTime(2026, 12, 14, 20), minutes: 20),
        ],
        entries: library,
        size: const Size(412, 3000),
      );
      final grid = find.descendant(
        of: find.byType(HeatmapGrid),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter != null,
        ),
      );
      final box = tester.getTopLeft(grid.first);
      final size = tester.getSize(grid.first);
      // Today (Tue 15 Dec) is column 52, row 1.
      await tester.tapAt(box + Offset(size.width - 15 + 6, 20 + 15 + 6));
      await tester.pumpAndSettle();
      expect(find.text('TUE 15 DEC 2026'), findsOneWidget);
      expect(find.byKey(const Key('sessions.row.s1')), findsOneWidget);
      expect(find.byKey(const Key('sessions.row.s2')), findsOneWidget);
      expect(
        find.byKey(const Key('sessions.row.s3')),
        findsNothing,
      ); // the 14th
      // The book of each row is named.
      expect(
        find.descendant(
          of: find.byKey(const Key('sessions.row.s2')),
          matching: find.text('Emma'),
        ),
        findsOneWidget,
      );
      expect(find.text('55 min · 2 sessions'), findsOneWidget);
    });

    test('day titles', () {
      expect(dayTitle(DayKey(2026, 12, 15)), 'Tue 15 Dec 2026');
    });
  });

  group('finished timeline (T749)', () {
    final shelf = [
      entry('f1', 'Emma', percent: 1, lastReadAt: DateTime(2026, 12, 3, 21)),
      entry(
        'f2',
        'Persuasion',
        percent: 0.99,
        lastReadAt: DateTime(2026, 6, 9),
      ),
      entry('f3', 'Dracula', percent: 0.5, lastReadAt: DateTime(2026, 12, 1)),
      entry('f4', 'Walden', percent: 1, lastReadAt: DateTime(2025, 3, 5)),
    ];

    testWidgets('books finished per month, and this year as covers', (
      tester,
    ) async {
      await pump(tester, entries: shelf, size: const Size(412, 3000));
      expect(find.text('FINISHED'), findsOneWidget);
      // Two this year (Dec and Jun); Walden finished last March is not in this year or the 12 months.
      expect(find.text('2 in 2026'), findsOneWidget);
      final strip = find.byKey(FinishedPanel.stripKey);
      expect(
        find.descendant(of: strip, matching: find.byType(CoverCard)),
        findsNWidgets(2),
      );
      // Newest first: Emma (Dec) then Persuasion (Jun).
      expect(
        tester
            .widgetList<CoverCard>(
              find.descendant(of: strip, matching: find.byType(CoverCard)),
            )
            .map((c) => c.title),
        ['Emma', 'Persuasion'],
      );
      final chart = find.descendant(
        of: find.byKey(FinishedPanel.panelKey),
        matching: find.byType(CustomPaint),
      );
      final box = tester.getRect(chart.first);
      await tester.tapAt(Offset(box.right - 5, box.top + 30));
      await tester.pump();
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(FinishedPanel.panelKey),
                matching: find.byKey(const Key('bars.tooltip')),
              ),
            )
            .data,
        'Dec 2026 · 1 book',
      );
    });

    testWidgets('nothing finished: says so and shows no strip', (tester) async {
      await pump(tester, entries: [shelf[2]], size: const Size(412, 3000));
      expect(find.text('No finished books yet'), findsOneWidget);
      expect(find.byKey(FinishedPanel.stripKey), findsNothing);
    });
  });

  group('pace panel (T746)', () {
    testWidgets('a line over weeks, gaps where nothing was read', (
      tester,
    ) async {
      await pump(
        tester,
        list: spread,
        entries: library,
        size: const Size(412, 2800),
      );
      expect(find.text('READING SPEED'), findsOneWidget);
      expect(find.text('Pages per hour, last 12 weeks'), findsOneWidget);
      // The week of Dec 14: 48,000 chars = 32 pages in 60 min.
      final chart = find.byKey(PacePanel.chartKey);
      final box = tester.getRect(
        find.descendant(of: chart, matching: find.byType(CustomPaint)).last,
      );
      await tester.tapAt(Offset(box.right - 10, box.top + 40));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('line.tooltip'))).data,
        'Week of 14 Dec · 32 pages/h',
      );
      await tester.tapAt(Offset(box.right - 10 - box.width / 12, box.top + 40));
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('line.tooltip'))).data,
        'Week of 7 Dec · no data',
      );
    });

    testWidgets('no progress yet: says so', (tester) async {
      await pump(tester, size: const Size(412, 2800));
      expect(find.text('Not enough reading yet'), findsOneWidget);
    });

    test('pace text', () {
      expect(formatPace(7.26), '7.3');
      expect(formatPace(32), '32');
    });
  });

  group('time of day panel (T745)', () {
    Future<void> tapBar(WidgetTester tester, int i, int of) async {
      final chart = find.byKey(TimeOfDayPanel.chartKey);
      final box = tester.getRect(
        find.descendant(of: chart, matching: find.byType(CustomPaint)).last,
      );
      await tester.tapAt(
        Offset(box.left + box.width * (i + 0.5) / of, box.top + 40),
      );
      await tester.pump();
    }

    String tip(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('bars.tooltip')).last).data!;

    testWidgets('hours: the busiest part of the day and a tooltip', (
      tester,
    ) async {
      await pump(
        tester,
        list: spread,
        entries: library,
        size: const Size(412, 2600),
      );
      expect(find.text('WHEN YOU READ'), findsOneWidget);
      // 09:00 holds 60 + 25 min, 20:00 holds 70 min.
      expect(find.text('Mostly in the morning'), findsOneWidget);
      await tapBar(tester, 9, 24);
      expect(tip(tester), '09:00 · 1 h 25 min');
      await tapBar(tester, 3, 24);
      expect(tip(tester), '03:00 · no reading');
    });

    testWidgets('weekdays: average per such day', (tester) async {
      await pump(
        tester,
        list: spread,
        entries: library,
        size: const Size(412, 2600),
      );
      await tester.tap(find.byKey(const Key('stats.dayview.Weekday')));
      await tester.pump();
      // Mondays: 20 + 60 + 25 min over 29 Mondays since 1 June.
      expect(find.text('Most on Mondays'), findsOneWidget);
      await tapBar(tester, 0, 7);
      expect(tip(tester), 'Mondays · 4 min on average');
      await tapBar(tester, 5, 7);
      expect(tip(tester), 'Saturdays · no reading');
    });

    testWidgets('nothing read', (tester) async {
      await pump(tester, size: const Size(412, 2600));
      expect(find.text('All time'), findsWidgets);
    });

    test('parts of the day', () {
      expect(partOfDay(4), 'night');
      expect(partOfDay(5), 'morning');
      expect(partOfDay(11), 'morning');
      expect(partOfDay(12), 'afternoon');
      expect(partOfDay(16), 'afternoon');
      expect(partOfDay(17), 'evening');
      expect(partOfDay(21), 'evening');
      expect(partOfDay(22), 'night');
      expect(partOfDay(0), 'night');
    });
  });

  group('reading time panel (T743)', () {
    Future<void> tall(WidgetTester tester) => pump(
      tester,
      list: spread,
      entries: library,
      size: const Size(412, 1800),
    );

    String tip(WidgetTester tester) =>
        tester.widget<Text>(find.byKey(const Key('bars.tooltip')).first).data!;

    testWidgets('week by default: seven bars, total in the caption', (
      tester,
    ) async {
      await tall(tester);
      expect(find.text('READING TIME'), findsOneWidget);
      // Dec 9..15 hold 15th (40 min), 14th (20), 13th... only 15 and 14 plus Dec 10 (10) = 70 min.
      expect(find.text('Last 7 days · 1 h 10 m'), findsOneWidget);
      final chart = find.byKey(ReadingTimePanel.chartKey);
      final box = tester.getRect(
        find.descendant(of: chart, matching: find.byType(CustomPaint)).last,
      );
      // The last of seven slots is today.
      await tester.tapAt(Offset(box.right - 10, box.top + 40));
      await tester.pump();
      expect(tip(tester), 'Tue 15 Dec · 40 min');
    });

    testWidgets('the toggle switches to 30 days and to 12 months', (
      tester,
    ) async {
      await tall(tester);
      await tester.tap(find.byKey(const Key('stats.range.Month')));
      await tester.pump();
      expect(find.text('Last 30 days · 1 h 10 m'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stats.range.Year')));
      await tester.pump();
      // Nov 2026 (60 min Emma) and Dec (70 min) and Jun (25 min).
      expect(find.text('Last 12 months · 2 h 35 m'), findsOneWidget);
      final chart = find.byKey(ReadingTimePanel.chartKey);
      final box = tester.getRect(
        find.descendant(of: chart, matching: find.byType(CustomPaint)).last,
      );
      await tester.tapAt(Offset(box.right - 5, box.top + 40));
      await tester.pump();
      expect(tip(tester), 'Dec 2026 · 1 h 10 min');
      await tester.tap(find.byKey(const Key('stats.range.Week')));
      await tester.pump();
      expect(find.text('Last 7 days · 1 h 10 m'), findsOneWidget);
    });

    testWidgets('nothing read: the chart says so', (tester) async {
      await pump(tester, size: const Size(412, 1800));
      expect(find.text('Last 7 days'), findsOneWidget);
      expect(find.text('Nothing read in this period'), findsOneWidget);
    });
  });

  testWidgets('golden: phone', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      finished: [1],
      size: const Size(412, 1100),
    );
    await expectLater(
      find.byType(StatsScreen),
      matchesGoldenFile('goldens/stats_phone.png'),
    );
  });

  testWidgets('golden: desktop', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      finished: [1],
      size: const Size(1440, 900),
      platform: TargetPlatform.windows,
    );
    await expectLater(
      find.byType(StatsScreen),
      matchesGoldenFile('goldens/stats_desktop.png'),
    );
  });

  testWidgets('golden: nothing read yet', (tester) async {
    await pump(tester, size: const Size(412, 1100));
    await expectLater(
      find.byType(StatsScreen),
      matchesGoldenFile('goldens/stats_empty.png'),
    );
  });
}
