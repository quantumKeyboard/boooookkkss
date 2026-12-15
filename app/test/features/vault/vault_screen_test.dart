import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/vault/vault_providers.dart';
import 'package:boooookkkss/features/vault/vault_screen.dart';
import 'package:boooookkkss/main.dart' show BoooookkkssApp;
import 'package:data/data.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ButtonStyleButton;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_export_target.dart';
import '../library/library_harness.dart';

VocabCard card(
  String id,
  String word, {
  String? lemma,
  String? bookId = 'b1',
  String? sentence,
  List<VocabSense> senses = const [],
  bool range = true,
  int day = 1,
}) => VocabCard(
  id: id,
  word: word,
  lemma: lemma ?? word.toLowerCase(),
  createdAt: DateTime.utc(2026, 12, day),
  bookId: bookId,
  sentence: sentence,
  range: range && bookId != null
      ? TextRange(
          start: Anchor(bookId: bookId, chapter: 0, offset: 5),
          end: Anchor(bookId: bookId, chapter: 0, offset: 5 + word.length),
          quote: word,
        )
      : null,
  snapshot: senses.isEmpty ? null : VocabSnapshot(senses: senses),
);

void main() {
  setUpAll(loadDesignSystemFonts);

  final cards = [
    card(
      'a',
      'Ephemeral',
      sentence: 'It was an ephemeral joy, gone by noon.',
      day: 3,
      senses: const [
        VocabSense(
          pos: 'adjective',
          gloss: 'lasting a very short time',
          synonyms: [
            'fleeting',
            'passing',
            'brief',
            'momentary',
            'short-lived',
          ],
        ),
        VocabSense(pos: 'noun', gloss: 'a short-lived thing', synonyms: []),
      ],
    ),
    card(
      'b',
      'Ran',
      lemma: 'run',
      bookId: 'b2',
      sentence: 'He ran to the gate.',
      day: 2,
      senses: const [
        VocabSense(
          pos: 'verb',
          gloss: 'move fast on foot',
          synonyms: ['sprint'],
        ),
      ],
    ),
    card('c', 'Cloudy', bookId: 'gone', day: 1, range: false),
  ];
  final library = [
    entry('b1', 'Persuasion'),
    entry('b2', 'Emma', presence: BookPresence.cloud),
  ];

  late AppDatabase db;
  setUp(() => db = AppDatabase.inMemory());
  tearDown(() => db.close());

  List<Override> overrides(
    List<VocabCard> list, {
    List<Annotation> annotations = const [],
  }) => libraryOverrides(
    entries: library,
    extra: [
      appDatabaseProvider.overrideWith((ref) async => db),
      allVocabProvider.overrideWith((ref) => Stream.value(list)),
      allAnnotationsProvider.overrideWith((ref) => Stream.value(annotations)),
    ],
  );

  Future<void> pump(
    WidgetTester tester,
    List<VocabCard> list, {
    Size size = const Size(412, 915),
    TargetPlatform platform = TargetPlatform.android,
  }) => pumpLibrary(
    tester,
    size: size,
    overrides: overrides(list),
    platform: platform,
    location: '/vault',
  );

  testWidgets('the vault shows a card per saved word, newest first', (
    tester,
  ) async {
    await pump(tester, cards);
    expect(find.text('VAULT'), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('b')), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(VaultScreen.cardKey('a'))).dy,
      lessThan(tester.getTopLeft(find.byKey(VaultScreen.cardKey('b'))).dy),
    );
  });

  testWidgets(
    'a card: lemma, first sense, at most four synonyms, bold word, book',
    (tester) async {
      await pump(tester, cards);
      final a = find.byKey(VaultScreen.cardKey('a'));
      expect(
        find.descendant(of: a, matching: find.text('ephemeral')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: a,
          matching: find.textContaining('lasting a very short time'),
        ),
        findsOneWidget,
      );
      final syn = tester.widget<Text>(
        find.descendant(
          of: a,
          matching: find.byKey(const Key('vault.card.synonyms')),
        ),
      );
      expect(syn.data, 'Synonyms: fleeting, passing, brief, momentary');
      expect(
        find.descendant(of: a, matching: find.text('PERSUASION')),
        findsOneWidget,
      );
      // The second sense is not on the card.
      expect(find.textContaining('a short-lived thing'), findsNothing);
      final sentence = tester.widget<Text>(
        find.descendant(
          of: a,
          matching: find.byKey(const Key('vault.card.sentence')),
        ),
      );
      final spans = (sentence.textSpan! as TextSpan).children!.cast<TextSpan>();
      final bold = spans.where((s) => s.style?.fontWeight == FontWeight.w800);
      expect(bold.map((s) => s.text), ['ephemeral']);
    },
  );

  testWidgets('the search narrows by word, definition, sentence and book', (
    tester,
  ) async {
    await pump(tester, cards);
    Future<void> type(String q) async {
      await tester.enterText(find.byKey(VaultScreen.searchKey), q);
      await tester.pump();
    }

    await type('sprint');
    expect(find.byKey(VaultScreen.cardKey('a')), findsNothing);
    expect(find.byKey(VaultScreen.cardKey('b')), findsOneWidget);
    await type('persuasion');
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('b')), findsNothing);
    await type('short time');
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
    await type('zzz');
    expect(find.byKey(const Key('vault.nomatch')), findsOneWidget);
    await type('');
    expect(find.byKey(VaultScreen.cardKey('b')), findsOneWidget);
  });

  testWidgets('a book chip filters, and a second tap clears it', (
    tester,
  ) async {
    await pump(tester, cards);
    await tester.tap(find.byKey(VaultScreen.bookChipKey('b2')));
    await tester.pump();
    expect(find.byKey(VaultScreen.cardKey('b')), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('a')), findsNothing);
    await tester.tap(find.byKey(VaultScreen.bookChipKey('b2')));
    await tester.pump();
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
  });

  testWidgets('a preset book filter (from book detail) is applied', (
    tester,
  ) async {
    await pumpLibrary(
      tester,
      size: const Size(412, 915),
      overrides: [
        ...overrides(cards),
        vaultBookFilterProvider.overrideWith(() => _Filter('b1')),
      ],
      location: '/vault',
    );
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('b')), findsNothing);
  });

  testWidgets('a tap opens the detail with every saved sense', (tester) async {
    await pump(tester, cards);
    await tester.tap(find.byKey(VaultScreen.cardKey('a')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vault.detail')), findsOneWidget);
    expect(find.byKey(const Key('vault.detail.sense.0')), findsOneWidget);
    expect(find.byKey(const Key('vault.detail.sense.1')), findsOneWidget);
    expect(find.textContaining('short-lived'), findsWidgets);
    // Every synonym, not four.
    expect(find.textContaining('short-lived'), findsWidgets);
    expect(find.byKey(const Key('vault.detail.open')), findsOneWidget);
    expect(find.byKey(const Key('vault.detail.remove')), findsOneWidget);
  });

  testWidgets(
    'a book that is not on this device says so and cannot be opened',
    (tester) async {
      await pump(tester, cards);
      await tester.tap(
        find.byKey(VaultScreen.cardKey('b')),
      ); // Emma is cloud-only
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vault.detail.notondevice')), findsOneWidget);
      expect(find.text('This book is not on this device.'), findsOneWidget);
      final open = tester.widget<ButtonStyleButton>(
        find.byKey(const Key('vault.detail.open')),
      );
      expect(open.onPressed, isNull);
    },
  );

  testWidgets('a card of a book that is gone says so too', (tester) async {
    await pump(tester, cards);
    await tester.tap(find.byKey(VaultScreen.cardKey('c')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vault.detail.nosense')), findsOneWidget);
    expect(find.byKey(const Key('vault.detail.notondevice')), findsOneWidget);
  });

  testWidgets('Remove in the detail deletes the card and closes the sheet', (
    tester,
  ) async {
    final book = await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/x',
      sizeBytes: 1,
      title: 't',
    );
    final saved = await db.vocab.add(
      word: 'Moot',
      lemma: 'moot',
      bookId: book.id,
    );
    await pump(tester, [saved]);
    await tester.tap(find.byKey(VaultScreen.cardKey(saved.id)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('vault.detail.remove')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vault.detail')), findsNothing);
    // Undoable for 5 s: written when the window ends.
    expect(find.text('"Moot" removed'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(await tester.runAsync(() => db.vocab.watchAll().first), isEmpty);
  });

  testWidgets('swiping a card away deletes it', (tester) async {
    final saved = (await tester.runAsync(
      () => db.vocab.add(word: 'Moot', lemma: 'moot'),
    ))!;
    await pump(tester, [saved]);
    await tester.drag(
      find.byKey(VaultScreen.cardKey(saved.id)),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(find.byKey(VaultScreen.cardKey(saved.id)), findsNothing);
    expect(find.text('"Moot" removed'), findsOneWidget);
    expect(
      await tester.runAsync(() => db.vocab.watchAll().first),
      hasLength(1),
      reason: 'not written inside the undo window',
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    expect(await tester.runAsync(() => db.vocab.watchAll().first), isEmpty);
  });

  testWidgets('Undo after a swipe brings the card back and writes nothing', (
    tester,
  ) async {
    final saved = (await tester.runAsync(
      () => db.vocab.add(word: 'Moot', lemma: 'moot'),
    ))!;
    await pump(tester, [saved]);
    await tester.drag(
      find.byKey(VaultScreen.cardKey(saved.id)),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(VaultScreen.cardKey(saved.id)), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.byKey(VaultScreen.cardKey(saved.id)), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    expect(
      await tester.runAsync(() => db.vocab.watchAll().first),
      hasLength(1),
    );
  });

  testWidgets('with no saved words: the empty state, no search field', (
    tester,
  ) async {
    await pump(tester, const []);
    expect(find.byKey(const Key('vault.empty')), findsOneWidget);
    expect(
      find.text('Look up a word while reading and save it here.'),
      findsOneWidget,
    );
    expect(find.byKey(VaultScreen.searchKey), findsNothing);
  });

  testWidgets('the Notes tab switches section and back', (tester) async {
    await pump(tester, cards);
    await tester.tap(find.byKey(VaultScreen.tabKey(VaultSection.notes)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vault.notes.empty')), findsOneWidget);
    expect(find.byKey(VaultScreen.cardKey('a')), findsNothing);
    await tester.tap(find.byKey(VaultScreen.tabKey(VaultSection.words)));
    await tester.pumpAndSettle();
    expect(find.byKey(VaultScreen.cardKey('a')), findsOneWidget);
  });

  group('export footer', () {
    // The export runs in an isolate and on the database: let real time pass between frames.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    late MemoryExportTarget target;
    List<Override> exportOverrides() => [
      exportFolderProvider.overrideWith((ref) async => _Folder(target)),
      annotationExporterProvider.overrideWith(
        (ref) async => AnnotationExporter(
          db: db,
          outline: (_) async =>
              (outline: const <OutlineItem>[], fixedLayout: false),
        ),
      ),
    ];

    setUp(() => target = MemoryExportTarget('notes'));

    testWidgets('Words: Export all words writes one note per word', (
      tester,
    ) async {
      final saved = (await tester.runAsync(
        () => db.vocab.add(
          word: 'Moot',
          lemma: 'moot',
          sentence: 'A moot point.',
        ),
      ))!;
      await pumpLibrary(
        tester,
        size: const Size(412, 915),
        overrides: [
          ...overrides([saved]),
          ...exportOverrides(),
        ],
        location: '/vault',
      );
      expect(find.byKey(const Key('vault.words.footer')), findsOneWidget);
      expect(find.text('Export all words…'), findsOneWidget);
      await tester.tap(find.byKey(const Key('export.run')));
      await settle(tester);
      expect(find.textContaining('Exported 1 word'), findsOneWidget);
      expect(
        target.folder('Vocabulary')!.files['moot.md'],
        contains('> A **moot** point.'),
      );
    });

    testWidgets('Notes: Export all notes… runs and reports', (tester) async {
      await pumpLibrary(
        tester,
        size: const Size(412, 915),
        overrides: [
          ...overrides(
            [card('a', 'Moot')],
            annotations: [
              Annotation(
                id: 'h',
                bookId: 'b1',
                kind: AnnotationKind.highlight,
                range: TextRange(
                  start: const Anchor(bookId: 'b1', chapter: 0, offset: 0),
                  end: const Anchor(bookId: 'b1', chapter: 0, offset: 2),
                  quote: 'ab',
                ),
                color: HighlightColor.yellow,
                createdAt: DateTime.utc(2026),
                updatedAt: DateTime.utc(2026),
              ),
            ],
          ),
          ...exportOverrides(),
        ],
        location: '/vault',
      );
      await tester.tap(find.byKey(VaultScreen.tabKey(VaultSection.notes)));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('vault.notes.footer')), findsOneWidget);
      expect(find.text('Export all notes…'), findsOneWidget);
      await tester.tap(find.byKey(const Key('export.run')));
      await settle(tester);
      expect(
        find.text('No highlights or notes to export yet.'),
        findsOneWidget,
      );
    });

    testWidgets('no footer while there is nothing saved', (tester) async {
      await pump(tester, const []);
      expect(find.byKey(const Key('vault.words.footer')), findsNothing);
    });
  });

  group('goldens', () {
    const desktop = Size(1440, 900);
    const phone = Size(412, 915);

    Future<void> shot(WidgetTester tester, String name) => expectLater(
      find.byType(BoooookkkssApp),
      matchesGoldenFile('goldens/$name.png'),
    );

    testWidgets('list, phone', (tester) async {
      await pump(tester, cards, size: phone);
      await shot(tester, 'vault_phone');
    });

    testWidgets('list, desktop', (tester) async {
      await pump(
        tester,
        cards,
        size: desktop,
        platform: TargetPlatform.windows,
      );
      await shot(tester, 'vault_desktop');
    });

    testWidgets('empty, phone', (tester) async {
      await pump(tester, const [], size: phone);
      await shot(tester, 'vault_empty_phone');
    });

    testWidgets('empty, desktop', (tester) async {
      await pump(
        tester,
        const [],
        size: desktop,
        platform: TargetPlatform.windows,
      );
      await shot(tester, 'vault_empty_desktop');
    });
  });
}

class _Folder implements ExportFolder {
  _Folder(this.target);

  final ExportTarget target;

  @override
  Future<ExportTarget?> current() async => target;

  @override
  Future<ExportTarget?> pick() async => target;
}

class _Filter extends VaultBookFilterNotifier {
  _Filter(this.id);

  final String id;

  @override
  String? build() => id;
}
