import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart'
    show appDatabaseProvider;
import 'package:boooookkkss/features/stats/sessions_sheet.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ReadingSession _s(String id, String book, DateTime at, int minutes) =>
    ReadingSession(
      id: id,
      bookId: book,
      deviceId: 'd',
      startedAt: at,
      endedAt: at.add(Duration(minutes: minutes)),
      activeSeconds: minutes * 60,
      charsRead: 3000,
    );

void main() {
  setUpAll(loadDesignSystemFonts);

  late AppDatabase db;
  late String bookId;
  late ProviderContainer container;

  Future<void> setup(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.inMemory();
    await tester.runAsync(() async {
      final b = await db.books.ensureOpened(
        partialHash: 'h',
        format: BookFormat.epub,
        localPath: '/x',
        sizeBytes: 1,
        title: 'Emma',
      );
      bookId = b.id;
      await db.sessions.save(_s('s1', bookId, DateTime(2026, 12, 15, 21), 30));
      await db.sessions.save(_s('s2', bookId, DateTime(2026, 12, 14, 8), 20));
    });
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
    );
    addTearDown(() async {
      container.dispose();
      await tester.runAsync(db.close);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: BkTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('open'),
                onPressed: () => showBookSessions(context, bookId),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await _settle(tester);
  }

  Future<int> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => db.sessions.watchBook(bookId).first))!
          .length;

  testWidgets('delete one: hidden at once, the total drops, Undo restores', (
    tester,
  ) async {
    await setup(tester);
    expect(find.byKey(const Key('sessions.row.s1')), findsOneWidget);
    expect(find.text('50 min · 2 sessions'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sessions.delete.s1')));
    await _settle(tester);
    expect(find.byKey(const Key('sessions.row.s1')), findsNothing);
    expect(find.text('20 min · 1 session'), findsOneWidget);
    expect(find.byKey(const Key('undo.banner')), findsOneWidget);
    expect(await stored(tester), 2, reason: 'nothing written yet');

    await tester.tap(find.byKey(const Key('undo.banner.undo')));
    await _settle(tester);
    expect(find.byKey(const Key('sessions.row.s1')), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(await stored(tester), 2);
  });

  testWidgets('after the window the tombstone is written and stats follow', (
    tester,
  ) async {
    await setup(tester);
    container.listen(sessionsProvider, (_, _) {});
    await tester.tap(find.byKey(const Key('sessions.delete.s1')));
    await _settle(tester);
    await tester.pump(const Duration(seconds: 6));
    await _settle(tester);
    expect(await stored(tester), 1);
    expect(container.read(sessionsProvider).value, hasLength(1));
    expect(container.read(pendingDeletesProvider), isEmpty);
  });

  testWidgets(
    'Delete all shows count and time, cancel keeps, confirm deletes',
    (tester) async {
      await setup(tester);
      await tester.tap(find.byKey(const Key('sessions.deleteAll')));
      await _settle(tester);
      expect(find.text('Delete 2 reading sessions?'), findsOneWidget);
      expect(find.textContaining('50 min of reading time'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm.cancel')));
      await _settle(tester);
      expect(await stored(tester), 2);

      await tester.tap(find.byKey(const Key('sessions.deleteAll')));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('confirm.ok')));
      await _settle(tester);
      expect(await stored(tester), 0);
      expect(find.byKey(const Key('sessions.empty')), findsOneWidget);
    },
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}
