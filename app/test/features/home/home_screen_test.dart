import 'package:boooookkkss/features/library/library_cover.dart';
import 'package:boooookkkss/features/reader/book_opener.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:boooookkkss/shell/continue_reading.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_overrides.dart';
import '../library/library_harness.dart' show coverPicture;
import '../reader/fakes.dart';

final _book = Book(
  id: 'b1',
  partialHash: 'h',
  format: BookFormat.epub,
  title: 'Emma',
  author: 'Jane Austen',
  addedAt: DateTime.utc(2026),
  lastOpenedAt: DateTime.utc(2026, 12),
);

final class _FakeOpener implements BookOpener {
  final opened = <String>[];

  @override
  Future<Book> openFile(String path) async {
    opened.add(path);
    return _book;
  }
}

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('Open a book: picks a file, records it, shows the reader', (
    tester,
  ) async {
    final opener = _FakeOpener();
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          ...appTestOverrides(reading: null),
          pickBookFileProvider.overrideWithValue(
            () async => '/books/emma.epub',
          ),
          bookOpenerProvider.overrideWith((ref) async => opener),
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook(_book, FakeBookDocument()),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
    await tester.pumpAndSettle();
    expect(opener.opened, ['/books/emma.epub']);
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('recent books are listed and open the reader', (tester) async {
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          ...appTestOverrides(recent: [_book], reading: null),
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook(_book, FakeBookDocument()),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    // No cover yet: the tile stands in, with the title and author.
    final recent = find.byKey(HomeScreen.recentBookKey('b1'));
    expect(
      find.descendant(of: recent, matching: find.text('Jane Austen')),
      findsOneWidget,
    );
    await tester.tap(recent);
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('the pill opens the book it shows', (tester) async {
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          ...appTestOverrides(
            reading: const ContinueReading(
              bookId: 'b1',
              title: 'Emma',
              percent: 0.4,
            ),
          ),
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook(_book, FakeBookDocument()),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue reading · 40 %'.toUpperCase()), findsWidgets);
    await tester.tap(find.byType(ContinuePill));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('recent books and the pill show covers when there are some', (
    tester,
  ) async {
    final cover = await tester.runAsync(
      () => coverPicture(const Color(0xFF1F7A70), const Color(0xFF0B1F1D)),
    );
    final withCover = Book(
      id: 'b1',
      partialHash: 'h',
      format: BookFormat.epub,
      title: 'Emma',
      addedAt: DateTime.utc(2026),
      coverPath: 'c.jpg',
    );
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          ...appTestOverrides(
            recent: [withCover],
            reading: const ContinueReading(
              bookId: 'b1',
              title: 'Emma',
              percent: 0.4,
              coverPath: 'c.jpg',
            ),
          ),
          coverImageProvider.overrideWith(
            (ref, path) => path == null ? null : cover,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    final card = tester.widget<CoverCard>(
      find.descendant(
        of: find.byKey(HomeScreen.recentBookKey('b1')),
        matching: find.byType(CoverCard),
      ),
    );
    expect(card.image, isNotNull);
    expect(
      tester.getSize(find.byKey(HomeScreen.recentBookKey('b1'))).width,
      112,
    );
    expect(
      tester.widget<ContinuePill>(find.byType(ContinuePill)).cover,
      isNotNull,
    );
  });

  test('continueReadingProvider: the latest book with its progress', () async {
    final container = ProviderContainer(
      overrides: [
        recentBooksProvider.overrideWith((ref) => Stream.value([_book])),
        bookProgressProvider.overrideWith(
          (ref, id) => Stream.value(
            BookProgress(
              anchor: Anchor(bookId: id, chapter: 1, offset: 2),
              percent: 0.25,
              updatedAt: DateTime.utc(2026),
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(continueReadingProvider, (_, _) {});
    await container.read(recentBooksProvider.future);
    await container.read(bookProgressProvider('b1').future);
    final reading = container.read(continueReadingProvider)!;
    expect(
      (reading.bookId, reading.title, reading.percent),
      ('b1', 'Emma', 0.25),
    );
  });
}
