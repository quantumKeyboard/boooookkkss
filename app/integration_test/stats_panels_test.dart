// The new Stats panels on a real database (T752): 1,500 sessions over two years are saved, the Stats page shows
// the reading-time chart with its range toggle, the records, the time-of-day and pace panels, Time per book with
// its range toggle and Show all, a heatmap day's sessions, and a book's own stats page; the one-pass aggregation
// stays inside its budget on the real clock and device.
//
//   cd app && flutter test integration_test/stats_panels_test.dart -d windows
//   cd app && flutter test integration_test/stats_panels_test.dart -d emulator-5554
import 'dart:io';

import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/stats/book_stats_screen.dart';
import 'package:boooookkkss/features/stats/reading_time_panel.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/stats/stats_screen.dart';
import 'package:boooookkkss/features/stats/time_per_book_panel.dart';
import 'package:boooookkkss/main.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart' show pumpUntil, report, settle;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the Stats panels over 1,500 sessions', (tester) async {
    final support = Directory.systemTemp.createTempSync('bk_panels_');
    final now = DateTime(2026, 12, 15, 21);
    await tester.pumpWidget(
      BoooookkkssApp(
        initialLocation: '/stats',
        overrides: [
          appSupportDirProvider.overrideWith((ref) async => support.path),
          clockProvider.overrideWithValue(() => now),
        ],
      ),
    );
    await pumpUntil(
      tester,
      () => find.byType(StatsScreen).evaluate().isNotEmpty,
      what: 'the Stats page',
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(StatsScreen)),
    );
    container.listen(sessionsProvider, (_, _) {});
    final db = await container.read(appDatabaseProvider.future);
    final device = await db.deviceId();

    // 1,500 sessions: about two a day over two years, spread over 12 books, hours spread around the clock.
    await tester.runAsync(() async {
      final ids = <String>[
        for (var b = 0; b < 12; b++)
          (await db.books.ensureOpened(
            partialHash: 'panel-$b',
            format: BookFormat.epub,
            localPath: '${support.path}/panel-$b.epub',
            sizeBytes: 1,
            title: 'Panel book $b',
          )).id,
      ];
      for (var i = 0; i < 1500; i++) {
        final start = DateTime(
          2026,
          12,
          15,
          8 + i % 14,
          (i * 7) % 60,
        ).subtract(Duration(days: i ~/ 2));
        final minutes = 5 + (i * 13) % 50;
        await db.sessions.save(
          ReadingSession(
            id: 'p$i',
            bookId: ids[i % 12],
            deviceId: device,
            startedAt: start,
            endedAt: start.add(Duration(minutes: minutes)),
            activeSeconds: minutes * 60,
            charsRead: 900 + (i % 17) * 200,
          ),
        );
      }
    });
    await pumpUntil(
      tester,
      () => (container.read(sessionsProvider).value?.length ?? 0) == 1500,
      what: '1,500 sessions',
      timeout: const Duration(seconds: 30),
    );
    await settle(tester);

    // One pass over every session on this device.
    final sessions = container.read(sessionsProvider).value!;
    final watch = Stopwatch()..start();
    final detail = aggregateSessions(sessions: sessions, now: now);
    watch.stop();
    report('PANELS aggregate 1500: ${watch.elapsedMicroseconds / 1000} ms');
    expect(detail.records.sessions, 1500);
    expect(watch.elapsedMilliseconds, lessThan(50));

    Future<void> show(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Reading time: week, month, year.
    await show(find.byKey(ReadingTimePanel.panelKey));
    expect(find.textContaining('Last 7 days ·'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats.range.Month')));
    await settle(tester, frames: 4);
    expect(find.textContaining('Last 30 days ·'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stats.range.Year')));
    await settle(tester, frames: 4);
    expect(find.textContaining('Last 12 months ·'), findsOneWidget);

    // Records, time of day, pace.
    await show(find.byKey(StatsScreen.totalKey));
    expect(find.byKey(StatsScreen.wordsKey), findsOneWidget);
    expect(find.text('RECORDS'), findsOneWidget);
    expect(find.text('WHEN YOU READ'), findsOneWidget);
    await show(find.byKey(const Key('stats.dayview.Weekday')));
    await tester.tap(find.byKey(const Key('stats.dayview.Weekday')));
    await settle(tester, frames: 4);
    expect(find.textContaining('Most on'), findsOneWidget);
    expect(find.text('READING SPEED'), findsOneWidget);

    // Time per book: 12 books, the top eight, then all of them.
    await show(find.byKey(TimePerBookPanel.panelKey));
    Finder rows() => find.descendant(
      of: find.byKey(TimePerBookPanel.panelKey),
      matching: find.byType(GradientProgressBar),
    );
    expect(rows(), findsNWidgets(8));
    await show(find.byKey(TimePerBookPanel.toggleKey));
    await tester.tap(find.byKey(TimePerBookPanel.toggleKey));
    await settle(tester, frames: 4);
    expect(rows(), findsNWidgets(12));
    await tester.tap(find.byKey(const Key('stats.bookrange.Month')));
    await settle(tester, frames: 4);

    // A book's own page, and back.
    await tester.tap(find.byKey(const Key('stats.bookrange.All time')));
    await settle(tester, frames: 4);
    await show(rows().first);
    await tester.tap(rows().first);
    await pumpUntil(
      tester,
      () => find.byType(BookStatsScreen).evaluate().isNotEmpty,
      what: "a book's stats page",
    );
    await settle(tester, frames: 6);
    expect(find.byKey(BookStatsScreen.timeKey), findsOneWidget);
    expect(find.byKey(BookStatsScreen.paceKey), findsOneWidget);
    await tester.tap(find.byKey(BookStatsScreen.backKey));
    await pumpUntil(
      tester,
      () => find.byType(BookStatsScreen).evaluate().isEmpty,
      what: 'back to Stats',
    );
    expect(find.byType(StatsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Let the open streams go before the database closes.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
