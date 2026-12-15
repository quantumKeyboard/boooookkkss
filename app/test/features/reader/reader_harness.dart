import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/reader/tile_cache.dart';
import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// A reader screen over [doc] with an in-memory database, at a given size in logical pixels.
final class ReaderHarness {
  ReaderHarness(this.doc, {AppDatabase? db, this.hash = 'h'})
    : db = db ?? AppDatabase.inMemory();

  final FakeBookDocument doc;
  final String hash;
  final AppDatabase db;
  late final String bookId;
  late final ProviderContainer container;

  /// Whether tear-down closes [db] (false when another harness reuses it).
  var closeDb = true;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 600),
    List<Override> overrides = const [],
    bool recordSessions = false,
    bool captions = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final book = await db.books.ensureOpened(
        partialHash: hash,
        format: doc.format,
        localPath: '/fake',
        sizeBytes: 1,
        title: doc.title,
      );
      bookId = book.id;
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          chapterScanEnabledProvider.overrideWithValue(false),
          sessionRecordingEnabledProvider.overrideWithValue(recordSessions),
          readerCaptionEnabledProvider.overrideWithValue(captions),
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook(book, doc),
          ),
          ...overrides,
        ],
      );
    });
    addTearDown(() async {
      container.read(tileCacheProvider).clear();
      container.dispose();
      if (closeDb) await tester.runAsync(db.close);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: GoRouter(
            initialLocation: readerRoute(bookId),
            routes: [
              GoRoute(path: '/', builder: (_, _) => const Text('home')),
              GoRoute(
                path: readerRoutePattern,
                builder: (_, s) =>
                    ReaderScreen(bookId: s.pathParameters['bookId']!),
              ),
            ],
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// Lets real async work (drift, tiles) finish, pumping frames and fake-clock timers (debounces) in
  /// between: each round is 30 ms of real time and 60 ms of fake time.
  Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Waits for [future] by pumping (it may depend on work queued in the test's fake-async zone, which
  /// `runAsync` alone would deadlock on).
  Future<T> resolve<T>(WidgetTester tester, Future<T> future) async {
    T? value;
    Object? error;
    var done = false;
    future.then(
      (v) {
        value = v;
        done = true;
      },
      onError: (Object e) {
        error = e;
        done = true;
      },
    );
    for (var i = 0; i < 100 && !done; i++) {
      await settle(tester, rounds: 1);
    }
    if (!done) fail('future did not complete');
    if (error != null) throw error!;
    return value as T;
  }

  /// Leaves the reader (its screen is replaced); the controller is disposed.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const SizedBox()),
    );
    await settle(tester);
  }

  ReaderController get controller =>
      container.read(readerControllerProvider(bookId).notifier);

  ReaderState? get state =>
      container.read(readerControllerProvider(bookId)).value;

  Anchor? get position => state?.position;
}
