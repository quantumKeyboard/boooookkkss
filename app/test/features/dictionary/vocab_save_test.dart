import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/vocab_saver.dart';
import 'package:data/data.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

// Glyph i of chapter 0 sits at y 5i..5i+5 on screen (scroll mode), x 20-30.
const _text = 'Hello world. Running fast! Zzyzx is odd. ';

final class _Dict implements Dictionary {
  @override
  Future<Entry?> lookup(String word) async {
    switch (word.toLowerCase()) {
      case 'world':
        return Entry(
          word: 'world',
          queried: word,
          senses: [
            for (var i = 1; i <= 5; i++)
              Sense(
                lemma: 'world',
                pos: PartOfSpeech.noun,
                gloss: 'world sense $i',
                examples: const [],
                synonyms: [for (var j = 1; j <= 10; j++) 'syn$i$j'],
                antonyms: const [],
              ),
          ],
        );
      case 'running':
        return Entry(
          word: 'run',
          queried: word,
          senses: [
            Sense(
              lemma: 'run',
              pos: PartOfSpeech.verb,
              gloss: 'move fast',
              examples: const [],
              synonyms: const ['sprint'],
              antonyms: const [],
            ),
          ],
        );
    }
    return null;
  }

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<void> close() async {}
}

Offset _glyph(int i) => Offset(22, 5.0 * i + 2.5);

Anchor _a(int offset) => Anchor(bookId: 'b', chapter: 0, offset: offset);

void main() {
  group('trimBookWord', () {
    test('cuts punctuation off both ends and moves the anchors', () {
      final w = trimBookWord("'hello,", _a(10), _a(17))!;
      expect(w.word, 'hello');
      expect((w.start.offset, w.end.offset), (11, 16));
    });

    test('keeps inner apostrophes and hyphens', () {
      final w = trimBookWord("don't-stop", _a(0), _a(10))!;
      expect(w.word, "don't-stop");
      expect((w.start.offset, w.end.offset), (0, 10));
    });

    test('nothing left is null', () {
      expect(trimBookWord("'-'", _a(0), _a(3)), isNull);
    });
  });

  test('snapshotOf keeps three senses and eight synonyms each', () async {
    final e = (await _Dict().lookup('world'))!;
    final s = snapshotOf(e);
    expect(s.senses, hasLength(3));
    expect(s.senses.first.synonyms, hasLength(8));
    expect(s.senses.first.pos, 'noun');
    expect(s.senses.first.gloss, 'world sense 1');
  });

  test('saving twice at one place makes one card', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final book = await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/x',
      sizeBytes: 1,
      title: 't',
    );
    final saver = VocabSaver(
      repo: db.vocab,
      doc: FakeBookDocument(
        contentTop: 10,
        contentBottom: 510,
        text: (c) => c == 0 ? _text : 'x',
      ),
    );
    Anchor at(int o) => Anchor(bookId: book.id, chapter: 0, offset: o);
    final first = await saver.save(word: 'world', start: at(6), end: at(11));
    final second = await saver.save(word: 'world', start: at(6), end: at(11));
    expect(second.id, first.id);
    expect(await db.vocab.watchBook(book.id).first, hasLength(1));
    // The same word elsewhere is another card.
    await saver.save(word: 'world', start: at(100), end: at(105));
    expect(await db.vocab.watchBook(book.id).first, hasLength(2));
  });

  group('in the reader', () {
    List<Override> overrides() => [
      dictionaryProvider.overrideWith((ref) async => _Dict()),
      dictionaryStatusProvider.overrideWith(
        (ref) => Stream.value(const Ready('/db', bundled: false)),
      ),
      dictionaryInstallProvider.overrideWithValue(() async {}),
    ];

    Future<ReaderHarness> open(WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = ReaderHarness(
        FakeBookDocument(
          contentTop: 10,
          contentBottom: 510,
          text: (c) => c == 0 ? _text : 'x',
        ),
      );
      await h.pump(tester, size: const Size(400, 800), overrides: overrides());
      return h;
    }

    Future<void> lookup(WidgetTester tester, ReaderHarness h, String w) async {
      final i = _text.indexOf(w) + 1;
      for (var n = 0; n < 2; n++) {
        final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await g.down(_glyph(i));
        await g.up(timeStamp: const Duration(milliseconds: 20));
        await h.settle(tester, rounds: 1);
      }
      await h.settle(tester, rounds: 4);
    }

    Future<List<VocabCard>> cards(WidgetTester tester, ReaderHarness h) async =>
        (await tester.runAsync(() => h.db.vocab.watchBook(h.bookId).first))!;

    testWidgets(
      'Save adds a card with the sentence, book, range and snapshot',
      (tester) async {
        final h = await open(tester);
        await lookup(tester, h, 'world');
        expect(find.byKey(const Key('lookup.save')), findsOneWidget);
        await tester.tap(find.byKey(const Key('lookup.save')));
        await h.settle(tester, rounds: 6);
        final card = (await cards(tester, h)).single;
        expect(card.word, 'world');
        expect(card.lemma, 'world');
        expect(card.bookId, h.bookId);
        expect(card.sentence, 'Hello world.');
        final r = card.range!;
        expect((r.start.chapter, r.start.offset, r.end.offset), (0, 6, 11));
        expect(r.quote, 'world');
        expect(r.prefix, 'Hello ');
        expect(card.snapshot!.senses, hasLength(3));
        expect(card.snapshot!.senses.first.synonyms, hasLength(8));
        // The bar now says Saved.
        expect(find.byKey(const Key('lookup.saved')), findsOneWidget);
        expect(find.byKey(const Key('lookup.save')), findsNothing);
      },
    );

    testWidgets('a form is filed under its lemma, keeping the word as read', (
      tester,
    ) async {
      final h = await open(tester);
      await lookup(tester, h, 'Running');
      await tester.tap(find.byKey(const Key('lookup.save')));
      await h.settle(tester, rounds: 6);
      final card = (await cards(tester, h)).single;
      expect(card.word, 'Running');
      expect(card.lemma, 'run');
      expect(card.sentence, 'Running fast!');
    });

    testWidgets('Remove tombstones the card and Save returns', (tester) async {
      final h = await open(tester);
      await lookup(tester, h, 'world');
      await tester.tap(find.byKey(const Key('lookup.save')));
      await h.settle(tester, rounds: 6);
      await tester.tap(find.byKey(const Key('lookup.remove')));
      await h.settle(tester, rounds: 6);
      expect(await cards(tester, h), isEmpty);
      expect(find.byKey(const Key('lookup.save')), findsOneWidget);
      expect(find.byKey(const Key('lookup.saved')), findsNothing);
    });

    testWidgets('a word that is not in WordNet saves without a snapshot', (
      tester,
    ) async {
      final h = await open(tester);
      await lookup(tester, h, 'Zzyzx');
      expect(find.text('No entry for “Zzyzx”.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('lookup.save')));
      await h.settle(tester, rounds: 6);
      final card = (await cards(tester, h)).single;
      expect(card.word, 'Zzyzx');
      expect(card.lemma, 'zzyzx');
      expect(card.snapshot, isNull);
      expect(card.sentence, 'Zzyzx is odd.');
    });

    testWidgets('a saved word is underlined: a tap opens its popup with Saved '
        'and Remove', (tester) async {
      final h = await open(tester);
      await lookup(tester, h, 'world');
      await tester.tap(find.byKey(const Key('lookup.save')));
      await h.settle(tester, rounds: 6);
      await tester.tapAt(const Offset(390, 790)); // close
      await h.settle(tester, rounds: 4);
      // Saved words are underlined (T610): one tap on the word opens the popup.
      await tester.tapAt(_glyph(_text.indexOf('world') + 1));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.saved')), findsOneWidget);
      expect(find.byKey(const Key('lookup.remove')), findsOneWidget);
      expect(find.byKey(const Key('lookup.save')), findsNothing);
    });

    testWidgets('no Save row while a synonym is being looked up', (
      tester,
    ) async {
      final h = await open(tester);
      await lookup(tester, h, 'world');
      await tester.tap(find.byKey(const Key('lookup.chip.syn11')));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.back')), findsOneWidget);
      expect(find.byKey(const Key('lookup.save')), findsNothing);
      await tester.tap(find.byKey(const Key('lookup.back')));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.save')), findsOneWidget);
    });
  });
}
