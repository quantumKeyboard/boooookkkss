import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';
import '../reader/fakes.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  final emma = entry(
    'emma',
    'Emma',
    author: 'Jane Austen',
    percent: 0.43,
    lastReadAt: DateTime.utc(2026, 3),
    dominantColor: 0xFF8A3B2E,
  );

  Future<void> pump(
    WidgetTester tester, {
    LibraryEntry? e,
    Size size = phoneSize,
    TargetPlatform platform = TargetPlatform.android,
    bool withCover = true,
    List<Override> extra = const [],
    bool tall = false,
  }) async {
    final cover = withCover
        ? await tester.runAsync(
            () =>
                coverPicture(const Color(0xFF8A3B2E), const Color(0xFF2B1410)),
          )
        : null;
    await pumpLibrary(
      tester,
      size: tall ? Size(size.width, 1700) : size,
      platform: platform,
      cover: cover,
      location: bookDetailRoute((e ?? emma).book.id),
      overrides: libraryOverrides(
        entries: [e ?? emma],
        shelves: [shelf('', 1)],
        cover: cover,
        extra: [
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook((e ?? emma).book, FakeBookDocument()),
          ),
          ...extra,
        ],
      ),
    );
  }

  testWidgets('shows the book, its progress and the later-phase rows', (
    tester,
  ) async {
    await pump(tester, tall: true);
    expect(find.text('EMMA'), findsOneWidget);
    expect(find.text('JANE AUSTEN'), findsOneWidget);
    expect(find.text('PROGRESS'), findsOneWidget);
    expect(find.text('43 %'), findsOneWidget);
    expect(find.textContaining('43 % read'), findsOneWidget);
    expect(find.text('WHERE YOU LEFT OFF'), findsOneWidget);
    expect(find.text('No recap yet'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Highlights'), findsOneWidget);
    expect(find.text('Vocab from this book'), findsOneWidget);
    // Never a page count before the book has been laid out (proposal 317).
    expect(
      find.textContaining(RegExp('pages?', caseSensitive: false)),
      findsNothing,
    );
    expect(find.byKey(BookDetailScreen.notOnDeviceKey), findsNothing);
  });

  testWidgets('not started says so', (tester) async {
    await pump(tester, e: entry('x', 'Dune'), tall: true);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.text('0 %'), findsOneWidget);
  });

  testWidgets('Continue opens the reader on the book', (tester) async {
    await pump(tester, tall: true);
    await tester.tap(find.byKey(BookDetailScreen.continueKey));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(
      tester.widget<ReaderScreen>(find.byType(ReaderScreen)).bookId,
      'emma',
    );
  });

  testWidgets('Continue answers a touch on its upper half too', (tester) async {
    await pump(tester, tall: true);
    // The button straddles the sheet's top edge: its upper half is above the sheet.
    final c = tester.getCenter(find.byKey(BookDetailScreen.continueKey));
    await tester.tapAt(c - const Offset(0, 24));
    await tester.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
  });

  testWidgets('a cloud-only book says so instead of Continue', (tester) async {
    await pump(
      tester,
      e: entry('c', 'Cloudy', presence: BookPresence.cloud),
      tall: true,
    );
    expect(find.byKey(BookDetailScreen.notOnDeviceKey), findsOneWidget);
    expect(find.text('Not on this device'), findsOneWidget);
    expect(find.byKey(BookDetailScreen.continueKey), findsNothing);
  });

  testWidgets('back returns to the library', (tester) async {
    await pump(tester, tall: true);
    await tester.tap(find.byKey(BookDetailScreen.backKey));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('a missing book shows a message and a way back', (tester) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      location: bookDetailRoute('gone'),
      overrides: libraryOverrides(entries: [emma], shelves: [shelf('', 1)]),
    );
    expect(find.text('This book is no longer in the library.'), findsOneWidget);
    await tester.tap(find.byKey(BookDetailScreen.backKey));
    await tester.pumpAndSettle();
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('tapping a grid cover opens the detail; back returns', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: phoneSize,
      overrides: libraryOverrides(entries: [emma], shelves: [shelf('', 1)]),
    );
    await tester.tap(find.byKey(LibraryScreen.coverKey('emma')).first);
    await tester.pumpAndSettle();
    expect(find.byType(BookDetailScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(BookDetailScreen),
        matching: find.text('EMMA'),
      ),
      findsWidgets, // the title, and the fallback tile (this test has no cover)
    );
    await tester.tap(find.byKey(BookDetailScreen.backKey));
    await tester.pumpAndSettle();
    expect(find.byType(BookDetailScreen), findsNothing);
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('golden: phone, coloured cover', (tester) async {
    await pump(tester);
    await expectLater(
      find.byType(BookDetailScreen),
      matchesGoldenFile('goldens/detail_phone.png'),
    );
  });

  testWidgets('golden: fallback tile and no dominant colour', (tester) async {
    await pump(
      tester,
      e: entry('f', 'The Long Way Round', author: 'Anon', coverPath: null),
      withCover: false,
    );
    await expectLater(
      find.byType(BookDetailScreen),
      matchesGoldenFile('goldens/detail_fallback.png'),
    );
  });

  testWidgets('golden: desktop 640 column', (tester) async {
    await pump(tester, size: desktopSize, platform: TargetPlatform.windows);
    await expectLater(
      find.byType(BookDetailScreen),
      matchesGoldenFile('goldens/detail_desktop.png'),
    );
  });

  testWidgets('Highlights opens the book highlights; a pick opens the reader '
      'there', (tester) async {
    final at = Anchor(bookId: emma.book.id, chapter: 2, offset: 40);
    final hl = Annotation(
      id: 'h1',
      bookId: emma.book.id,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: at,
        end: Anchor(bookId: emma.book.id, chapter: 2, offset: 50),
        quote: 'a fine quote',
      ),
      color: HighlightColor.green,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    await pump(
      tester,
      tall: true,
      extra: [
        bookAnnotationsProvider.overrideWith((ref, id) => Stream.value([hl])),
        bookOutlineProvider.overrideWith(
          (ref, id) async => (
            outline: [
              OutlineItem(
                level: 0,
                title: 'Chapter Three',
                target: Anchor(bookId: id, chapter: 2, offset: 0),
              ),
            ],
            fixedLayout: false,
          ),
        ),
      ],
    );
    expect(find.byKey(const Key('detail.notes')), findsOneWidget);
    await tester.tap(find.byKey(const Key('detail.highlights')));
    await tester.pumpAndSettle();
    expect(find.text('a fine quote'), findsOneWidget);
    expect(find.text('Chapter Three'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ann.row.h1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ReaderScreen), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReaderScreen)),
    );
    expect(container.read(readerStartProvider(emma.book.id)), at);
  });
}
