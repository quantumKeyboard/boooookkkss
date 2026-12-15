import 'package:boooookkkss/features/annotations/annotations_sheet.dart'
    show AnnotationFilter;
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/vault/notes_section.dart';
import 'package:boooookkkss/features/vault/vault_providers.dart';
import 'package:boooookkkss/features/vault/vault_screen.dart';
import 'package:boooookkkss/main.dart' show BoooookkkssApp;
import 'package:design_system/design_system.dart' show Pressable;
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../library/library_harness.dart';
import '../reader/fakes.dart';

Annotation ann(
  String id,
  String bookId, {
  AnnotationKind kind = AnnotationKind.highlight,
  String? quote,
  String? note,
  int chapter = 0,
  int offset = 0,
  int minute = 0,
  HighlightColor color = HighlightColor.yellow,
}) => Annotation(
  id: id,
  bookId: bookId,
  kind: kind,
  range: TextRange(
    start: Anchor(bookId: bookId, chapter: chapter, offset: offset),
    end: Anchor(
      bookId: bookId,
      chapter: chapter,
      offset: kind == AnnotationKind.bookmark ? offset : offset + 3,
    ),
    quote: quote,
  ),
  color: color,
  note: note,
  createdAt: DateTime.utc(2026, 12, 1, 0, minute),
  updatedAt: DateTime.utc(2026, 12, 1, 0, minute),
);

void main() {
  setUpAll(loadDesignSystemFonts);

  final all = [
    ann('e1', 'b2', quote: 'a quiet garden', minute: 9, chapter: 3),
    ann(
      'p2',
      'b1',
      kind: AnnotationKind.note,
      quote: 'second in the book',
      note: 'think about this',
      minute: 8,
      chapter: 5,
      offset: 12,
      color: HighlightColor.blue,
    ),
    ann('p1', 'b1', quote: 'first in the book', minute: 7, chapter: 1),
    ann('pb', 'b1', kind: AnnotationKind.bookmark, minute: 6, chapter: 2),
  ];
  final library = [
    entry('b1', 'Persuasion'),
    entry('b2', 'Emma', presence: BookPresence.cloud),
  ];

  List<Override> overrides(List<Annotation> list) => libraryOverrides(
    entries: library,
    extra: [
      allAnnotationsProvider.overrideWith((ref) => Stream.value(list)),
      allVocabProvider.overrideWith((ref) => Stream.value(const [])),
      openedBookProvider.overrideWith(
        (ref, id) async => OpenedBook(library.first.book, FakeBookDocument()),
      ),
    ],
  );

  Future<void> pump(
    WidgetTester tester,
    List<Annotation> list, {
    Size size = const Size(412, 915),
    TargetPlatform platform = TargetPlatform.android,
  }) async {
    await pumpLibrary(
      tester,
      size: size,
      overrides: overrides(list),
      platform: platform,
      location: '/vault',
    );
    await tester.tap(find.byKey(VaultScreen.tabKey(VaultSection.notes)));
    await tester.pumpAndSettle();
  }

  double y(WidgetTester tester, Key k) => tester.getTopLeft(find.byKey(k)).dy;

  testWidgets(
    'grouped by book, the newest group first, rows in reading order',
    (tester) async {
      await pump(tester, all);
      expect(
        y(tester, NotesSection.headerKey('b2')),
        lessThan(y(tester, NotesSection.headerKey('b1'))),
      );
      expect(find.text('EMMA'), findsOneWidget);
      expect(find.text('PERSUASION'), findsOneWidget);
      expect(
        y(tester, NotesSection.rowKey('p1')),
        lessThan(y(tester, NotesSection.rowKey('pb'))),
      );
      expect(
        y(tester, NotesSection.rowKey('pb')),
        lessThan(y(tester, NotesSection.rowKey('p2'))),
      );
    },
  );

  testWidgets('a row: the quote, the note and where it is; no book is opened', (
    tester,
  ) async {
    await pump(tester, all);
    final row = find.byKey(NotesSection.rowKey('p2'));
    expect(
      find.descendant(of: row, matching: find.text('second in the book')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('think about this')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: row, matching: find.text('Part 6')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(NotesSection.rowKey('pb')),
        matching: find.text('Bookmark'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('the chips keep one kind', (tester) async {
    await pump(tester, all);
    await tester.tap(find.byKey(NotesSection.chipKey(AnnotationFilter.notes)));
    await tester.pump();
    expect(find.byKey(NotesSection.rowKey('p2')), findsOneWidget);
    expect(find.byKey(NotesSection.rowKey('p1')), findsNothing);
    expect(find.byKey(NotesSection.headerKey('b2')), findsNothing);
    await tester.tap(
      find.byKey(NotesSection.chipKey(AnnotationFilter.bookmarks)),
    );
    await tester.pump();
    expect(find.byKey(NotesSection.rowKey('pb')), findsOneWidget);
    await tester.tap(find.byKey(NotesSection.chipKey(AnnotationFilter.all)));
    await tester.pump();
    expect(find.byKey(NotesSection.rowKey('e1')), findsOneWidget);
  });

  testWidgets('the search looks in the quote, the note and the title', (
    tester,
  ) async {
    await pump(tester, all);
    Future<void> type(String q) async {
      await tester.enterText(find.byKey(NotesSection.searchKey), q);
      await tester.pump();
    }

    await type('garden');
    expect(find.byKey(NotesSection.rowKey('e1')), findsOneWidget);
    expect(find.byKey(NotesSection.rowKey('p1')), findsNothing);
    await type('think about');
    expect(find.byKey(NotesSection.rowKey('p2')), findsOneWidget);
    await type('persuasion');
    expect(find.byKey(NotesSection.rowKey('p1')), findsOneWidget);
    expect(find.byKey(NotesSection.rowKey('e1')), findsNothing);
    await type('zzzz');
    expect(find.byKey(const Key('vault.notes.nomatch')), findsOneWidget);
  });

  testWidgets('a tap opens the reader at the annotation', (tester) async {
    await pump(tester, all);
    await tester.tap(find.byKey(NotesSection.rowKey('p2')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ReaderScreen), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReaderScreen)),
    );
    final start = container.read(readerStartProvider('b1'));
    expect(start?.chapter, 5);
    expect(start?.offset, 12);
  });

  testWidgets('a cloud-only book says so and does not open', (tester) async {
    await pump(tester, all);
    await tester.tap(find.byKey(NotesSection.rowKey('e1')));
    await tester.pump();
    expect(find.text('This book is not on this device.'), findsOneWidget);
    expect(find.byType(ReaderScreen), findsNothing);
  });

  testWidgets('empty: the ornament and what goes here', (tester) async {
    await pump(tester, const []);
    expect(find.byKey(const Key('vault.notes.empty')), findsOneWidget);
    expect(find.byKey(NotesSection.searchKey), findsNothing);
  });

  testWidgets('2,000 annotations build lazily', (tester) async {
    final many = [
      for (var i = 0; i < 2000; i++)
        ann(
          'n$i',
          'b1',
          quote: 'quote number $i',
          chapter: i ~/ 10,
          offset: i % 10,
          minute: i % 50,
        ),
    ];
    await pump(tester, many, size: const Size(412, 915));
    final built = find.byType(Pressable).evaluate().length;
    expect(built, lessThan(60));
    expect(find.byKey(NotesSection.rowKey('n0')), findsOneWidget);
    expect(find.byKey(NotesSection.rowKey('n1999')), findsNothing);
    // Scrolling to the end builds the last one.
    await tester.dragUntilVisible(
      find.byKey(NotesSection.rowKey('n1999')),
      find.byType(Scrollable).last,
      const Offset(0, -2000),
      maxIteration: 400,
    );
    expect(find.byKey(NotesSection.rowKey('n1999')), findsOneWidget);
  });

  group('goldens', () {
    Future<void> shot(WidgetTester tester, String name) => expectLater(
      find.byType(BoooookkkssApp),
      matchesGoldenFile('goldens/$name.png'),
    );

    testWidgets('notes, phone', (tester) async {
      await pump(tester, all);
      await shot(tester, 'notes_phone');
    });

    testWidgets('notes, desktop', (tester) async {
      await pump(
        tester,
        all,
        size: const Size(1440, 900),
        platform: TargetPlatform.windows,
      );
      await shot(tester, 'notes_desktop');
    });

    testWidgets('notes empty, phone', (tester) async {
      await pump(tester, const []);
      await shot(tester, 'notes_empty_phone');
    });
  });
}
