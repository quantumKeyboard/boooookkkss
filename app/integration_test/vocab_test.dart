// T621: the vocabulary flow end to end on a real book, on Windows and on the emulator:
// the database is absent → the popup offers Download → a damaged copy shows a checksum error → Retry gets the good one
// (a local HTTP server) → lookup works → Save → the word is underlined (its inflection too, and in a second book) →
// the Vault shows the card → Open in book → export writes Vocabulary/<word>.md linking the book → Remove with auto-sync
// on deletes the file → the Notes section lists an annotation and opens the reader there.
// The dictionary is a real database built from the builder's tiny WordNet sample (integration_test/support).
// Run: `flutter test integration_test/vocab_test.dart -d windows` (or `-d emulator-5554`).
import 'dart:io';

import 'package:boooookkkss/features/annotations/annotated_page.dart';
import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/selection.dart';
import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/vocab_underlines.dart';
import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart'
    show ReaderScreen;
import 'package:boooookkkss/features/vault/vault_providers.dart';
import 'package:boooookkkss/features/vault/vault_screen.dart';
import 'package:boooookkkss/features/vault/notes_section.dart';
import 'package:boooookkkss/main.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:domain/domain.dart' as d show Rect;
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';
import 'support/vocab_support.dart';

Offset mid(d.Rect r) => Offset((r.left + r.right) / 2, (r.top + r.bottom) / 2);

/// Words of the WordNet sample, grouped by lemma: a pair of different forms of one is what the test looks for.
const groups = <String, Set<String>>{
  'party': {'party', 'parties'},
  'study': {'study', 'studied', 'studies', 'studying'},
  'run': {'run', 'ran', 'running', 'runs'},
  'box': {'box', 'boxes'},
  'mouse': {'mouse', 'mice'},
  'goose': {'goose', 'geese'},
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('vocabulary end to end', (tester) async {
    relaxRootFfiBudget();
    final support = Directory.systemTemp.createTempSync('bk_vocab_');
    final exportDir = Directory('${support.path}/export')..createSync();
    final sample = await SampleDb.build(
      Directory('${support.path}/sample')..createSync(),
    );
    final server = await FlakyServer.start(sample.gz);
    addTearDown(server.close);
    var firstBook = testBook(support, epub: true);
    if (isGenerated(firstBook)) {
      // No Pride and Prejudice on this machine: the generated book gets words the sample dictionary knows.
      firstBook =
          (File('${support.path}/first.epub')..writeAsBytesSync(
                generatedEpub(
                  extra: 'A party came, then two more parties; the mice ran, a mouse ran.',
                ),
              ))
              .path;
    }
    var pick = firstBook;
    report('VOC book: $firstBook, server ${server.url}');

    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          appSupportDirProvider.overrideWith((ref) async => support.path),
          pickBookFileProvider.overrideWithValue(() async => pick),
          dictionaryStoreProvider.overrideWith(
            (ref) async => FileDictionaryStore(
              installDir: Directory('${support.path}/wordnet'),
              manifest: sample.manifest(server),
            ),
          ),
          exportFolderProvider.overrideWith((ref) async {
            final db = await ref.watch(appDatabaseProvider.future);
            return DesktopExportFolder(
              settings: db.settings,
              pickDirectory: () async => exportDir.path,
            );
          }),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Future<OpenReader> open() async {
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await pumpUntil(
        tester,
        () => find.byType(PageTiles).evaluate().isNotEmpty,
        what: 'the first page',
      );
      await settle(tester);
      return OpenReader(tester);
    }

    var reader = await open();
    final container = reader.container;
    final db = await container.read(appDatabaseProvider.future);
    final bookId = reader.bookId;

    // ---- find a word with two forms on the pages after a chapter start
    final outline = await reader.controller.outline();
    final chapterStart = outline[3.clamp(0, outline.length - 1)].target;
    reader.controller.goTo(chapterStart);
    await settle(tester);
    final layout = reader.state.layout!;
    final startPage = (await layout.geometry.locate(chapterStart)).page;
    final found = <String, List<({int page, PageWord word})>>{};
    for (var p = startPage; p < layout.pageCount && p < startPage + 120; p++) {
      final text = await layout.text.get(p);
      for (final w in pageWords(text)) {
        for (final e in groups.entries) {
          if (e.value.contains(w.lower)) {
            (found[e.key] ??= []).add((page: p, word: w));
          }
        }
      }
      if (found.values.any(
        (l) => l.map((x) => x.word.lower).toSet().length > 1,
      )) {
        break;
      }
    }
    final lemma = found.keys.firstWhere(
      (k) => found[k]!.map((x) => x.word.lower).toSet().length > 1,
      orElse: () => fail('no word with two forms found: $found'),
    );
    final hits = found[lemma]!;
    final target = hits.first;
    final other = hits.firstWhere((h) => h.word.lower != target.word.lower);
    report(
      'VOC lemma $lemma: save "${target.word.lower}" p${target.page}, '
      'inflection "${other.word.lower}" p${other.page}',
    );

    RegisteredPage registered(int page) => tester.state(
      find.byWidgetPredicate((w) => w is AnnotatedPage && w.page == page),
    ) as RegisteredPage;

    Future<Offset> showWord(({int page, PageWord word}) h) async {
      final text = await layout.text.get(h.page);
      final height =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      // goTo puts its anchor at the top edge, under the header: aim some characters earlier until the word is well
      // inside the window.
      for (final back in [900, 600, 400, 250, 150, 80, 0]) {
        reader.controller.goTo(
          Anchor(
            bookId: bookId,
            chapter: h.word.chapter,
            offset: (h.word.start - back).clamp(0, h.word.start),
          ),
        );
        await settle(tester);
        final at = registered(h.page)
            .toGlobal(mid(text.glyphs[h.word.first].box));
        if (at.dy > 90 && at.dy < height - 120) {
          report(
            'VOC word at $at in a window ${height.round()} high (back $back)',
          );
          return at;
        }
      }
      fail('the word never came into view');
    }

    // ---- look it up: double-click (desktop) or long-press then Look up (touch)
    final at = await showWord(target);
    if (Platform.isAndroid) {
      final g = await tester.startGesture(at, kind: PointerDeviceKind.touch);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 200));
      await g.up();
      await settle(tester, frames: 10);
      await tester.tap(find.byKey(const Key('toolbar.lookup')));
    } else {
      // As the widget tests do: pointer events carry their own clock, 100 ms apart.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: at);
      for (var i = 0; i < 2; i++) {
        await mouse.down(at, timeStamp: Duration(milliseconds: 1000 + i * 100));
        await mouse.up(timeStamp: Duration(milliseconds: 1020 + i * 100));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }
    await settle(tester, frames: 10);
    // ---- the database is absent: Download; the first copy is damaged
    await pumpUntil(
      tester,
      () => find.byKey(const Key('lookup.download')).evaluate().isNotEmpty,
      what: 'the Download button',
    );
    await tester.tap(find.byKey(const Key('lookup.download')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('lookup.retry')).evaluate().isNotEmpty,
      what: 'the checksum error and Retry',
    );
    expect(find.textContaining('checksum'), findsOneWidget);
    expect(
      File('${support.path}/wordnet/wordnet-3.0.db').existsSync(),
      isFalse,
    );
    await tester.tap(find.byKey(const Key('lookup.retry')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('lookup.save')).evaluate().isNotEmpty,
      what: 'the entry and Save to Vault',
    );
    expect(server.requests, 2);
    expect(find.byKey(const Key('lookup.word')), findsOneWidget);

    // ---- Save
    await tester.tap(find.byKey(const Key('lookup.save')));
    await pumpUntil(
      tester,
      () => find.byKey(const Key('lookup.saved')).evaluate().isNotEmpty,
      what: 'Saved',
    );
    final cards = await db.vocab.watchAll().first;
    expect(cards, hasLength(1));
    final card = cards.single;
    expect(card.lemma, lemma);
    expect(card.word.toLowerCase(), target.word.lower);
    expect(card.bookId, bookId);
    expect(card.sentence, isNotEmpty);
    report('VOC saved: "${card.word}" sentence "${card.sentence}"');

    // Close the popup (barrier tap), then the word is underlined, and so is its inflection.
    await tester.tapAt(const Offset(4, 4));
    await settle(tester, frames: 10);
    await pumpUntil(
      tester,
      () =>
          registered(target.page).underlines
              .any((u) => u.start == target.word.start),
      what: 'the underline on the saved word',
    );
    await showWord(other);
    await pumpUntil(
      tester,
      () =>
          registered(other.page).underlines
              .any((u) => u.start == other.word.start),
      what: 'the underline on the inflection',
    );

    // ---- a second book with the word in it: underlined there too
    await closeReader(tester, reader);
    final second = File('${support.path}/second.epub')
      ..writeAsBytesSync(
        generatedEpub(extra: 'The ${target.word.lower} was loud.'),
      );
    pick = second.path;
    reader = await open();
    expect(reader.bookId, isNot(bookId));
    await pumpUntil(
      tester,
      () => find
          .byWidgetPredicate((w) => w is AnnotatedPage && w.page == 0)
          .evaluate()
          .isNotEmpty,
      what: 'page 0',
    );
    await pumpUntil(
      tester,
      () => registered(0).underlines.isNotEmpty,
      what: 'the underline in the second book',
    );
    await closeReader(tester, reader);

    // ---- the Vault shows the card
    GoRouter.of(tester.element(find.byType(HomeScreen))).go('/vault');
    await settle(tester, frames: 10);
    await pumpUntil(
      tester,
      () => find.byKey(VaultScreen.cardKey(card.id)).evaluate().isNotEmpty,
      what: 'the card in the Vault',
    );
    expect(find.text(lemma), findsWidgets);

    // ---- Open in book: the reader opens at the word
    await tester.tap(find.byKey(VaultScreen.cardKey(card.id)));
    await settle(tester, frames: 10);
    await tester.ensureVisible(find.byKey(const Key('vault.detail.open')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(const Key('vault.detail.open')));
    await settle(tester, frames: 20);
    await pumpUntil(
      tester,
      () => find
          .byWidgetPredicate((w) => w is ReaderScreen && w.bookId == bookId)
          .evaluate()
          .isNotEmpty,
      what: 'the reader of the saved word\'s book',
    );
    await pumpUntil(
      tester,
      () => find.byType(PageTiles).evaluate().isNotEmpty,
      what: 'its first page',
    );
    await settle(tester);
    reader = OpenReader(tester, bookId: bookId);
    expect(reader.bookId, bookId);
    expect(reader.state.position.chapter, card.range!.start.chapter);
    await closeReader(tester, reader);

    // ---- export (manual), the note links the book; then auto-sync and Remove delete the file
    // Closing the reader returned to the Vault.
    await settle(tester, frames: 10);
    await tester.ensureVisible(find.byKey(const Key('export.run')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(const Key('export.run')));
    final file = File('${exportDir.path}/Vocabulary/$lemma.md');
    await pumpUntil(tester, file.existsSync, what: 'Vocabulary/$lemma.md');
    final note = file.readAsStringSync();
    final names = await (await container.read(
      annotationExporterProvider.future,
    )).bookNoteNames();
    final link = '[[${names[bookId]!.replaceAll(RegExp(r'\.md$'), '')}]]';
    expect(note, contains(link));
    expect(note, contains('**${card.word}**'));
    expect(note, contains('word: "$lemma"'));
    report('VOC note links $link');

    await tester.ensureVisible(find.byKey(const Key('export.autoSync')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(const Key('export.autoSync')));
    await settle(tester, frames: 10);
    await tester.tap(find.byKey(VaultScreen.cardKey(card.id)));
    await settle(tester, frames: 10);
    await tester.ensureVisible(find.byKey(const Key('vault.detail.remove')));
    await settle(tester, frames: 5);
    await tester.tap(find.byKey(const Key('vault.detail.remove')));
    await settle(tester, frames: 10);
    final gone = Stopwatch()..start();
    await pumpUntil(
      tester,
      () => !file.existsSync(),
      what: 'the note to be deleted',
      timeout: const Duration(seconds: 15),
    );
    report('VOC note deleted ${gone.elapsedMilliseconds} ms after Remove');
    expect(await db.vocab.watchAll().first, isEmpty);

    // ---- Notes: an annotation of the book is listed and opens the reader there
    final anchor = Anchor(bookId: bookId, chapter: 3, offset: 40);
    final ann = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: anchor,
        end: Anchor(bookId: bookId, chapter: 3, offset: 52),
        quote: 'a quoted line',
      ),
    );
    await tester.tap(find.byKey(VaultScreen.tabKey(VaultSection.notes)));
    await settle(tester, frames: 10);
    await pumpUntil(
      tester,
      () => find.byKey(NotesSection.rowKey(ann.id)).evaluate().isNotEmpty,
      what: 'the annotation in Notes',
    );
    await tester.tap(find.byKey(NotesSection.rowKey(ann.id)));
    await pumpUntil(
      tester,
      () => find.byType(PageTiles).evaluate().isNotEmpty,
      what: 'the reader from Notes',
    );
    await settle(tester);
    reader = OpenReader(tester, bookId: bookId);
    expect(reader.state.position.chapter, 3);
    await closeReader(tester, reader);
  });
}
