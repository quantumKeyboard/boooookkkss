// T714: reading makes sessions, the detail shows the time left and the Stats page shows the numbers, with a clock
// the test moves (docs/modules/stats.md). Run: `flutter test integration_test/stats_test.dart -d windows`
// (or `-d emulator-5554`).
import 'dart:async';
import 'dart:io';

import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/stats/stats_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

final class _Clock {
  _Clock() : now = DateTime(2026, 12, 15, 10);
  DateTime now;
  void advance(int seconds) => now = now.add(Duration(seconds: seconds));
  DateTime call() => now;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sessions, time remaining and the Stats page', (tester) async {
    relaxRootFfiBudget();
    final support = Directory.systemTemp.createTempSync('bk_stats_');
    final bookPath = testBook(support, epub: true);
    final clock = _Clock();
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          appSupportDirProvider.overrideWith((ref) async => support.path),
          pickBookFileProvider.overrideWithValue(() async => bookPath),
          clockProvider.overrideWithValue(clock.call),
          chapterScanDelayProvider.overrideWithValue(Duration.zero),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Future<void> scroll() async {
      await tester.drag(find.byType(ScrollReaderView), const Offset(0, -700));
      await settle(tester, frames: 6);
    }

    Future<OpenReader> openReader() async {
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await pumpUntil(
        tester,
        () => find.byType(ScrollReaderView).evaluate().isNotEmpty,
        what: 'the first page',
      );
      await settle(tester);
      return OpenReader(tester);
    }

    // ---- session 1: 30 + 110 + 120 (idle limit of a 290 s gap) + 20 = 280 s
    var r = await openReader();
    final container = r.container;
    final bookId = r.bookId;
    final db = await container.read(appDatabaseProvider.future);
    clock.advance(30);
    await scroll();
    await pumpUntil(
      tester,
      () => container.read(chapterLengthsProvider(bookId)).value != null,
      what: 'the chapter lengths scan',
    );
    clock.advance(110);
    await scroll();
    clock.advance(290);
    await scroll();
    clock.advance(20);
    await closeReader(tester, r);
    await settle(tester, frames: 10);
    var sessions = await db.sessions.watchAll().first;
    expect(sessions.length, 1);
    expect(sessions.single.activeSeconds, 280);
    expect(sessions.single.charsRead, greaterThan(0));
    expect(sessions.single.bookId, bookId);

    // ---- session 2, 40 minutes later: five scrolls 100 s apart + 20 s = 520 s
    clock.advance(40 * 60);
    r = await openReader();
    for (var i = 0; i < 5; i++) {
      clock.advance(100);
      await scroll();
    }
    clock.advance(20);
    await closeReader(tester, r);
    await settle(tester, frames: 10);
    sessions = await db.sessions.watchAll().first;
    expect(sessions.length, 2);
    expect(sessions.first.activeSeconds, 520);
    expect(sessions.first.startedAt.isAfter(sessions.last.startedAt), isTrue);

    // ---- the detail shows the time left from 800 s of reading in 2 sessions
    unawaited(
      GoRouter.of(tester.element(find.byType(Scaffold).first))
          .push<void>(bookDetailRoute(bookId)),
    );
    await pumpUntil(
      tester,
      () => find
          .textContaining('remaining · based on 2 reading sessions')
          .evaluate()
          .isNotEmpty,
      what: 'the time remaining on the detail',
    );
    report(
      'detail: ${tester.widget<Text>(find.textContaining('remaining · based on')).data}',
    );

    // ---- the Stats page
    await tester.tap(find.byKey(BookDetailScreen.backKey));
    await settle(tester);
    await tester.tap(find.text('Stats').first);
    await pumpUntil(
      tester,
      () => find.byType(StatsScreen).evaluate().isNotEmpty,
      what: 'the Stats page',
    );
    await settle(tester);
    String tile(Key k) => tester
        .widgetList<Text>(
          find.descendant(of: find.byKey(k), matching: find.byType(Text)),
        )
        .first
        .data!;
    expect(tile(StatsScreen.streakKey), '1');
    expect(tile(StatsScreen.weekKey), '13 m'); // 800 s
    expect(find.byType(HeatmapGrid), findsOneWidget);
    final summary = container.read(statsSummaryProvider);
    expect(summary.heatmap.last.level, 1); // 13 min today
    expect(summary.timePerBook.single.activeSeconds, 800);
  });
}
