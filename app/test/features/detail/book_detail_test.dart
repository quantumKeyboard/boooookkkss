import 'dart:async';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart'
    show bookProgressProvider;
import 'package:boooookkkss/features/stats/book_stats_screen.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/vault/vault_providers.dart';
import 'package:boooookkkss/features/vault/vault_screen.dart';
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
    List<VocabCard> saved = const [],
    bool tall = false,
    bool entriesStream = true,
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
        entriesStream: entriesStream,
        shelves: [shelf('', 1)],
        cover: cover,
        bookVocab: saved,
        extra: [
          openedBookProvider.overrideWith(
            (ref, id) async => OpenedBook((e ?? emma).book, FakeBookDocument()),
          ),
          ...extra,
        ],
      ),
    );
  }

  testWidgets(
    'Reading stats opens the stats page of the book and back returns',
    (tester) async {
      await pump(
        tester,
        tall: true,
        extra: [
          bookStatsDetailProvider.overrideWith(
            (ref, id) => aggregateSessions(
              sessions: const [],
              now: DateTime(2026, 12, 15),
            ),
          ),
          bookProgressProvider.overrideWith((ref, id) => Stream.value(null)),
          bookRemainingProvider.overrideWith((ref, id) => null),
        ],
      );
      await tester.ensureVisible(find.byKey(const Key('detail.stats')));
      await tester.tap(find.byKey(const Key('detail.stats')));
      await tester.pumpAndSettle();
      expect(find.byType(BookStatsScreen), findsOneWidget);
      await tester.tap(find.byKey(BookStatsScreen.backKey));
      await tester.pumpAndSettle();
      expect(find.byType(BookStatsScreen), findsNothing);
      expect(find.byType(BookDetailScreen), findsOneWidget);
    },
  );

  testWidgets('a book removed while its page is open leaves the page', (
    tester,
  ) async {
    final live = StreamController<List<LibraryEntry>>();
    addTearDown(live.close);
    await pump(
      tester,
      entriesStream: false,
      extra: [
        libraryEntriesProvider.overrideWith((ref) => live.stream),
        collectionsProvider.overrideWith((ref) => Stream.value(const [])),
        tagsProvider.overrideWith((ref) => Stream.value(const [])),
      ],
    );
    live.add([emma]);
    await tester.pumpAndSettle();
    expect(find.byKey(BookDetailScreen.menuKey), findsOneWidget);
    live.add(const []); // Remove from library, after the confirm
    await tester.pumpAndSettle();
    expect(find.byKey(BookDetailScreen.menuKey), findsNothing);
    expect(find.byKey(BookDetailScreen.notOnDeviceKey), findsNothing);
  });

  testWidgets('Reading sessions opens the sheet', (tester) async {
    await pump(tester, tall: true);
    await tester.tap(find.byKey(const Key('detail.sessions')));
    await tester.pumpAndSettle();
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  testWidgets('time remaining and the sessions it is based on', (tester) async {
    await pump(
      tester,
      tall: true,
      extra: [
        bookRemainingProvider.overrideWith(
          (ref, id) =>
              (time: const Duration(hours: 3, minutes: 20), sessions: 4),
        ),
      ],
    );
    expect(
      find.text('3 h 20 min remaining · based on 4 reading sessions'),
      findsOneWidget,
    );
    expect(find.textContaining('Reading time appears'), findsNothing);
  });

  testWidgets('without an estimate the caption keeps the percentage', (
    tester,
  ) async {
    await pump(
      tester,
      tall: true,
      extra: [bookRemainingProvider.overrideWith((ref, id) => null)],
    );
    expect(find.textContaining('43 % read'), findsOneWidget);
  });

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

  VocabCard word(String id, String w) => VocabCard(
    id: id,
    word: w,
    lemma: w.toLowerCase(),
    createdAt: DateTime.utc(2026, 12),
    bookId: 'emma',
    sentence: 'A sentence with $w in it.',
  );

  List<Override> vocab(List<VocabCard> cards) => [
    allVocabProvider.overrideWith((ref) => Stream.value(cards)),
  ];

  testWidgets(
    'Vocab from this book is dim, with no count, until a word is saved',
    (tester) async {
      await pump(tester, tall: true);
      final row = find.byKey(const Key('detail.vocab'));
      expect(row, findsOneWidget);
      expect(
        tester.getSemantics(row).flagsCollection.isEnabled.toString(),
        isNot('true'),
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      // Still on the detail screen.
      expect(find.text('PROGRESS'), findsOneWidget);
      expect(find.byType(VaultScreen), findsNothing);
    },
  );

  testWidgets(
    'Vocab from this book shows the count and opens the Vault on that book',
    (tester) async {
      await pump(
        tester,
        tall: true,
        saved: [word('1', 'Moot'), word('2', 'Ardent')],
        extra: vocab([word('1', 'Moot'), word('2', 'Ardent')]),
      );
      final row = find.byKey(const Key('detail.vocab'));
      expect(
        find.descendant(of: row, matching: find.text('2')),
        findsOneWidget,
      );
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.byType(VaultScreen), findsOneWidget);
      expect(find.byKey(VaultScreen.cardKey('1')), findsOneWidget);
      // The filter is set to this book: its chip is selected.
      final container = ProviderScope.containerOf(
        tester.element(find.byType(VaultScreen)),
      );
      expect(container.read(vaultBookFilterProvider), 'emma');
      expect(container.read(vaultSectionProvider), VaultSection.words);
    },
  );

  testWidgets('golden: phone, the Vocab row with a count', (tester) async {
    await pump(tester, tall: true, saved: [word('1', 'Moot')]);
    await expectLater(
      find.byType(BookDetailScreen),
      matchesGoldenFile('goldens/detail_vocab_row.png'),
    );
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
