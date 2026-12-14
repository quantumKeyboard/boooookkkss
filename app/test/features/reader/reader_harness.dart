import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/reader/tile_cache.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// A reader screen over [doc] with an in-memory database, at [size] logical pixels.
final class ReaderHarness {
  ReaderHarness(this.doc);

  final FakeBookDocument doc;
  final db = AppDatabase.inMemory();
  late final String bookId;
  late final ProviderContainer container;

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(400, 600),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final book = await db.books.ensureOpened(
        partialHash: 'h',
        format: doc.format,
        localPath: '/fake',
        sizeBytes: 1,
        title: doc.title,
      );
      bookId = book.id;
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook(book, doc),
          ),
        ],
      );
    });
    addTearDown(() async {
      container.read(tileCacheProvider).clear();
      container.dispose();
      await tester.runAsync(db.close);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: ReaderScreen(bookId: bookId)),
      ),
    );
    await settle(tester);
  }

  /// Lets real async work (drift, tiles, timers) finish, pumping frames in between.
  Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(
        const Duration(milliseconds: 60),
      ); // fake-clock timers (debounces)
    }
  }

  Anchor? get position =>
      container.read(readerControllerProvider(bookId)).value?.position;
}
