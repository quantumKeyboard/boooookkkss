import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/stats/daily_goal.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/stats/stats_screen.dart';
import 'package:data/data.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';

final now = DateTime(2026, 12, 15, 21);

ReadingSession s(int id, DateTime day, int minutes) => ReadingSession(
  id: 's$id',
  bookId: 'b1',
  deviceId: 'd',
  startedAt: day,
  endedAt: day.add(Duration(minutes: minutes)),
  activeSeconds: minutes * 60,
  charsRead: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadDesignSystemFonts);

  group('the goal setting', () {
    test('is saved and read back, and stays in range', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      ProviderContainer make() => ProviderContainer(
        overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
      );
      final a = make();
      expect(a.read(dailyGoalMinutesProvider), 20);
      a.read(dailyGoalMinutesProvider.notifier).set(45);
      expect(a.read(dailyGoalMinutesProvider), 45);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(await db.settings.get(dailyGoalSettingsKey), '45');
      a.dispose();

      final b = make();
      addTearDown(b.dispose);
      expect(b.read(dailyGoalMinutesProvider), 20); // until it is read
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(b.read(dailyGoalMinutesProvider), 45);
      b.read(dailyGoalMinutesProvider.notifier).set(1);
      expect(b.read(dailyGoalMinutesProvider), minDailyGoalMinutes);
      b.read(dailyGoalMinutesProvider.notifier).set(9999);
      expect(b.read(dailyGoalMinutesProvider), maxDailyGoalMinutes);
    });

    test('goal days are counted in a window that includes today', () {
      final today = DayKey(2026, 12, 15);
      final met = [
        today,
        today.addDays(-29),
        today.addDays(-30),
        today.addDays(1),
      ];
      expect(goalDaysIn(met, today, 30), 2);
      expect(goalDaysIn(met, today, 1), 1);
    });
  });

  group('screens', () {
    final list = [
      s(1, DateTime(2026, 12, 15, 20), 12), // today: 12 of 20
      s(2, DateTime(2026, 12, 14, 20), 25), // goal met
      s(3, DateTime(2026, 12, 13, 20), 20), // exactly the goal
      s(4, DateTime(2026, 12, 12, 20), 19), // just short
    ];

    Future<void> pump(
      WidgetTester tester, {
      String location = '/stats',
      List<ReadingSession> sessions = const [],
    }) => pumpLibrary(
      tester,
      size: const Size(412, 2800),
      location: location,
      overrides: libraryOverrides(
        extra: [
          clockProvider.overrideWithValue(() => now),
          statsSummaryProvider.overrideWith(
            (ref) => computeStats(
              sessions: sessions,
              finishedPercents: const [],
              now: now,
            ),
          ),
          statsDetailProvider.overrideWith(
            (ref) => aggregateSessions(sessions: sessions, now: now),
          ),
        ],
      ),
    );

    testWidgets('Today: progress against the goal and goal days', (
      tester,
    ) async {
      await pump(tester, sessions: list);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('8 min to go'), findsOneWidget);
      expect(find.text('12 m'), findsWidgets);
      expect(find.text('of 20 min'), findsOneWidget);
      expect(
        find.text('Goal met on 2 of the last 30 days · change it in Settings'),
        findsOneWidget,
      );
      expect(find.byKey(StatsScreen.heatmapKey), findsOneWidget);
    });

    testWidgets('Today: reaching the goal says so', (tester) async {
      await pump(tester, sessions: [s(1, DateTime(2026, 12, 15, 9), 30)]);
      expect(find.text('Goal reached'), findsOneWidget);
    });

    testWidgets('Settings: the stepper changes the goal in 5 minute steps', (
      tester,
    ) async {
      await pump(tester, location: '/settings');
      String value() =>
          tester.widget<Text>(find.byKey(DailyGoalSetting.valueKey)).data!;
      expect(value(), '20 min');
      await tester.ensureVisible(find.byKey(DailyGoalSetting.plusKey));
      await tester.tap(find.byKey(DailyGoalSetting.plusKey));
      await tester.pump();
      expect(value(), '25 min');
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.byKey(DailyGoalSetting.minusKey));
        await tester.pump();
      }
      expect(value(), '5 min'); // the lowest: the minus button is now off
      await tester.tap(find.byKey(DailyGoalSetting.minusKey));
      await tester.pump();
      expect(value(), '5 min');
    });
  });
}
