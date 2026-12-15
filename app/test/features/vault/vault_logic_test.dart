import 'package:boooookkkss/features/vault/vault_logic.dart';
import 'package:boooookkkss/features/vault/vocab_locator.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reader/fakes.dart';

VocabCard card(
  String id,
  String word, {
  String? lemma,
  String? bookId = 'b1',
  String? sentence,
  List<VocabSense> senses = const [],
  TextRange? range,
}) => VocabCard(
  id: id,
  word: word,
  lemma: lemma ?? word.toLowerCase(),
  createdAt: DateTime.utc(2026, 12, 15),
  bookId: bookId,
  sentence: sentence,
  range: range,
  snapshot: senses.isEmpty ? null : VocabSnapshot(senses: senses),
);

void main() {
  final cards = [
    card(
      'a',
      'Running',
      lemma: 'run',
      sentence: 'She was running to the gate.',
      senses: const [
        VocabSense(
          pos: 'verb',
          gloss: 'move fast by using feet',
          synonyms: ['sprint'],
        ),
      ],
    ),
    card('b', 'Garden', bookId: 'b2', sentence: 'A quiet garden.'),
    card('c', 'Mouse', bookId: null),
  ];
  const titles = {'b1': 'Persuasion', 'b2': 'Emma'};

  group('filterCards', () {
    test('no query, no book: everything, in order', () {
      expect([for (final c in filterCards(cards)) c.id], ['a', 'b', 'c']);
    });

    test('searches the word, the lemma, the gloss, a synonym, the sentence and the book', () {
      List<String> q(String s) => [
        for (final c in filterCards(cards, query: s, titles: titles)) c.id,
      ];
      expect(q('running'), ['a']);
      expect(q('RUN'), ['a']);
      expect(q('fast'), ['a']);
      expect(q('sprint'), ['a']);
      expect(q('gate'), ['a']);
      expect(q('quiet'), ['b']);
      expect(q('emma'), ['b']);
      expect(q('persuasion'), ['a']);
      expect(q('nothing like this'), isEmpty);
    });

    test('every word of the query has to match', () {
      List<String> q(String s) => [
        for (final c in filterCards(cards, query: s, titles: titles)) c.id,
      ];
      expect(q('quiet emma'), ['b']);
      expect(q('quiet persuasion'), isEmpty);
      expect(q('  quiet   '), ['b']);
    });

    test('a book filter keeps that book only (and cards without a book never match one)', () {
      expect([for (final c in filterCards(cards, bookId: 'b2')) c.id], ['b']);
      expect(filterCards(cards, bookId: 'zzz'), isEmpty);
    });

    test('the filters combine', () {
      expect(
        filterCards(cards, query: 'garden', bookId: 'b1', titles: titles),
        isEmpty,
      );
    });
  });

  group('sentenceParts', () {
    List<String> shape(List<SentencePart> p) => [
      for (final x in p) x.bold ? '[${x.text}]' : x.text,
    ];

    test('the word is bold, case kept', () {
      expect(shape(sentenceParts('Running is fun; running too.', 'running')), [
        '[Running]',
        ' is fun; running too.',
      ]);
    });

    test('a whole word only: not inside another word', () {
      expect(shape(sentenceParts('The rerun was fun, run on.', 'run')), [
        'The rerun was fun, ',
        '[run]',
        ' on.',
      ]);
    });

    test('a word at the end, and a word that is not there', () {
      expect(shape(sentenceParts('Go and run', 'run')), ['Go and ', '[run]']);
      expect(shape(sentenceParts('Nothing here', 'run')), ['Nothing here']);
      expect(shape(sentenceParts('Anything', '')), ['Anything']);
    });

    test('a word of a script without spaces is bold inside its sentence', () {
      expect(shape(sentenceParts('彼は言葉を選んだ。', '言葉')), ['彼は', '[言葉]', 'を選んだ。']);
    });

    test('punctuation next to the word does not count as part of it', () {
      expect(shape(sentenceParts('"Run!" she said.', 'run')), [
        '"',
        '[Run]',
        '!" she said.',
      ]);
    });
  });

  group('locateCard', () {
    TextRange rangeOf(
      String quote,
      int offset, {
      String prefix = '',
      String suffix = '',
    }) => TextRange(
      start: Anchor(bookId: 'b1', chapter: 0, offset: offset),
      end: Anchor(bookId: 'b1', chapter: 0, offset: offset + quote.length),
      quote: quote,
      prefix: prefix,
      suffix: suffix,
    );

    FakeBookDocument doc(String text) => FakeBookDocument(
      contentTop: 10,
      contentBottom: 510,
      text: (c) => c == 0 ? text : 'x',
    );

    test('the stored anchor when the book still has the word there', () async {
      final c = card(
        'a',
        'world',
        range: rangeOf('world', 6, prefix: 'Hello ', suffix: ' and'),
      );
      final at = await locateCard(doc('Hello world and more. '), c);
      expect((at!.chapter, at.offset), (0, 6));
    });

    test('a moved word is found by its context', () async {
      final c = card(
        'a',
        'world',
        range: rangeOf('world', 6, prefix: 'Hello ', suffix: ' and more.'),
      );
      final at = await locateCard(
        doc('A new first line. Hello world and more. '),
        c,
      );
      expect(at!.chapter, 0);
      expect(at.offset, 24);
    });

    test('a word that is gone, and a card without a range, are null', () async {
      final gone = card(
        'a',
        'world',
        range: rangeOf('world', 6, prefix: 'Hello ', suffix: ' and'),
      );
      expect(await locateCard(doc('Something else entirely. '), gone), isNull);
      expect(await locateCard(doc('Hello world'), card('b', 'world')), isNull);
    });
  });
}
