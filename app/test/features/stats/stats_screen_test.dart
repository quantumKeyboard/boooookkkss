import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/stats/stats_screen.dart';
import 'package:design_system/design_system.dart' show GradientProgressBar;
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
      size: const Size(412, 1400),
    );
    expect(find.text('LAST 12 MONTHS'), findsOneWidget);
    expect(find.text('5 days read'), findsOneWidget);
    expect(find.text('TIME PER BOOK'), findsOneWidget);
    final titles = ['Pride and Prejudice', 'Emma', 'Persuasion'];
    final y = [for (final t in titles) tester.getTopLeft(find.text(t)).dy];
    expect(y, [...y]..sort());
    expect(find.text('1 h 10 m'), findsOneWidget);
    expect(
      find.text('1 h'),
      findsNWidgets(2),
    ); // this week's tile and Emma's bar
    expect(find.text('25 m'), findsOneWidget);
    expect(find.byType(GradientProgressBar), findsNWidgets(3));
  });

  testWidgets('a book that left the library is still listed', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: [library.first],
      size: const Size(412, 1400),
    );
    expect(find.text('Unknown book'), findsNWidgets(2));
  });

  testWidgets('the heatmap shows a cell tooltip on tap', (tester) async {
    await pump(
      tester,
      list: spread,
      entries: library,
      size: const Size(412, 1400),
    );
    final grid = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter != null,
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
