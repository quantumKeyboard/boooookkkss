import 'package:boooookkkss/features/stats/book_stats_screen.dart';
import 'package:boooookkkss/features/stats/reading_time_panel.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';

final now = DateTime(2026, 12, 15, 21);

ReadingSession s(int id, DateTime day, int minutes, int chars) =>
    ReadingSession(
      id: 's$id',
      bookId: 'b1',
      deviceId: 'd',
      startedAt: day,
      endedAt: day.add(Duration(minutes: minutes)),
      activeSeconds: minutes * 60,
      charsRead: chars,
    );

final sessions = [
  s(1, DateTime(2026, 12, 15, 20), 40, 36000),
  s(2, DateTime(2026, 12, 14, 20), 20, 12000),
  s(3, DateTime(2026, 11, 2, 9), 60, 0),
];

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<void> pump(
    WidgetTester tester, {
    List<ReadingSession> list = const [],
    bool known = true,
    Size size = const Size(412, 1500),
    TargetPlatform platform = TargetPlatform.android,
  }) => pumpLibrary(
    tester,
    size: size,
    platform: platform,
    location: bookStatsRoute('b1'),
    overrides: libraryOverrides(
      entries: known ? [entry('b1', 'Pride and Prejudice')] : const [],
      extra: [
        clockProvider.overrideWithValue(() => now),
        bookStatsDetailProvider.overrideWith(
          (ref, id) => aggregateSessions(sessions: list, now: now),
        ),
        bookProgressProvider.overrideWith(
          (ref, id) => Stream.value(
            BookProgress(
              anchor: Anchor(bookId: 'b1', chapter: 0, offset: 0),
              percent: 0.4,
              updatedAt: now,
            ),
          ),
        ),
        bookRemainingProvider.overrideWith(
          (ref, id) => (time: const Duration(hours: 3), sessions: 3),
        ),
      ],
    ),
  );

  String text(WidgetTester tester, Key k) => tester
      .widgetList<Text>(
        find.descendant(of: find.byKey(k), matching: find.byType(Text)),
      )
      .map((t) => t.data)
      .join('|');

  testWidgets('title, progress and the figures of this book', (tester) async {
    await pump(tester, list: sessions);
    expect(find.text('Pride and Prejudice'), findsOneWidget);
    expect(
      text(tester, BookStatsScreen.progressKey),
      contains('3 h remaining · based on 3 reading sessions'),
    );
    expect(find.text('40 %'), findsOneWidget);
    // 120 min over 3 days; 48,000 chars = 32 pages in 2 h.
    expect(text(tester, BookStatsScreen.timeKey), '2 h|Time read|3 days');
    expect(text(tester, BookStatsScreen.sessionsKey), '3|Sessions|Longest 1 h');
    expect(
      text(tester, BookStatsScreen.averageKey),
      '40 m|Average session|Active time',
    );
    expect(
      text(tester, BookStatsScreen.paceKey),
      '16|Pages per hour|This book',
    );
    expect(text(tester, BookStatsScreen.firstKey), 'Nov 2|First read|2026');
    expect(text(tester, BookStatsScreen.lastKey), 'Dec 15|Last read|2026');
  });

  testWidgets('its own reading-time chart, with the same toggle', (
    tester,
  ) async {
    await pump(tester, list: sessions);
    expect(find.byType(ReadingTimePanel), findsOneWidget);
    // Dec 14 (20 min) and Dec 15 (40 min) are within the last 7 days.
    expect(find.text('Last 7 days · 1 h'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats.range.Year')));
    await tester.pump();
    expect(find.text('Last 12 months · 2 h'), findsOneWidget);
  });

  testWidgets('a book that was never read: dashes and a hint', (tester) async {
    await pump(tester);
    expect(text(tester, BookStatsScreen.timeKey), '0 m|Time read|0 days');
    expect(text(tester, BookStatsScreen.paceKey), '—|Pages per hour|This book');
    expect(text(tester, BookStatsScreen.firstKey), '—|First read');
  });

  testWidgets('a book that left the library keeps its name from history', (
    tester,
  ) async {
    await pump(tester, list: sessions, known: false);
    expect(find.text('Unknown book'), findsOneWidget);
  });

  testWidgets('a desktop shows three tiles to a row', (tester) async {
    await pump(
      tester,
      list: sessions,
      size: const Size(1440, 1000),
      platform: TargetPlatform.windows,
    );
    final y = {
      for (final k in [
        BookStatsScreen.timeKey,
        BookStatsScreen.sessionsKey,
        BookStatsScreen.averageKey,
      ])
        tester.getTopLeft(find.byKey(k)).dy,
    };
    expect(y.length, 1);
  });

  testWidgets('golden: phone', (tester) async {
    await pump(tester, list: sessions);
    await expectLater(
      find.byType(BookStatsScreen),
      matchesGoldenFile('goldens/book_stats_phone.png'),
    );
  });
}
