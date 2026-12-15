import 'package:annotations/annotations.dart';
import 'package:domain/domain.dart';
import 'package:test/test.dart';

final now = DateTime.utc(2026, 12, 15, 9, 30);

VocabCard card(
  String id,
  String word, {
  String lemma = 'run',
  String? bookId = 'b1',
  String? sentence,
  String prefix = '',
  VocabSnapshot? snapshot,
  int day = 1,
}) => VocabCard(
  id: id,
  word: word,
  lemma: lemma,
  createdAt: DateTime.utc(2026, 12, day, 8),
  bookId: bookId,
  sentence: sentence,
  range: bookId == null
      ? null
      : TextRange(
          start: Anchor(bookId: bookId, chapter: 2, offset: 40),
          end: Anchor(bookId: bookId, chapter: 2, offset: 40 + word.length),
          quote: word,
          prefix: prefix,
        ),
  snapshot: snapshot,
);

const runSnapshot = VocabSnapshot(
  senses: [
    VocabSense(
      pos: 'verb',
      gloss: 'move fast by using your feet',
      synonyms: ['sprint', 'dash'],
    ),
    VocabSense(pos: 'noun', gloss: 'a score in baseball', synonyms: []),
  ],
);

void main() {
  group('renderVocabNote', () {
    test('one card', () {
      final md = renderVocabNote('run', [
        VocabExportCard(
          card: card(
            'a',
            'ran',
            sentence: 'He ran to the gate.',
            prefix: 'He ',
            snapshot: runSnapshot,
          ),
          bookNoteName: 'Persuasion.md',
          location: 'Chapter 3',
        ),
      ], now: now);
      expect(md, '''
---
word: "run"
saved: 2026-12-01
books: ["[[Persuasion]]"]
tags: [vocabulary]
exported: 2026-12-15T09:30:00.000Z
---

# run

## Definitions

- *verb* — move fast by using your feet (synonyms: sprint, dash)
- *noun* — a score in baseball

## Seen in

> He **ran** to the gate.

— [[Persuasion]] · Chapter 3
''');
    });

    test('three cards from two books: oldest first, one link per book', () {
      final md = renderVocabNote('run', [
        VocabExportCard(
          card: card(
            'c',
            'running',
            bookId: 'b1',
            sentence: 'Running is fun.',
            day: 9,
          ),
          bookNoteName: 'Persuasion',
          location: 'Chapter 9',
        ),
        VocabExportCard(
          card: card(
            'a',
            'ran',
            bookId: 'b2',
            sentence: 'She ran home.',
            snapshot: runSnapshot,
            day: 2,
          ),
          bookNoteName: 'Emma',
          location: 'p. 12',
        ),
        VocabExportCard(
          card: card('b', 'run', bookId: 'b1', sentence: 'A long run.', day: 5),
          bookNoteName: 'Persuasion',
        ),
      ], now: now);
      expect(md, contains('saved: 2026-12-02\n'));
      expect(md, contains('books: ["[[Emma]]", "[[Persuasion]]"]\n'));
      expect(
        md.indexOf('She **ran** home.'),
        lessThan(md.indexOf('A long **run**.')),
      );
      expect(
        md.indexOf('A long **run**.'),
        lessThan(md.indexOf('**Running** is fun.')),
      );
      expect(md, contains('— [[Emma]] · p. 12\n'));
      expect(md, contains('— [[Persuasion]]\n')); // no location known
      expect(md, contains('— [[Persuasion]] · Chapter 9\n'));
      // The definitions are those saved with the first card that has any.
      expect(md, contains('- *verb* — move fast'));
    });

    test('a word that is not in WordNet has no definitions', () {
      final md = renderVocabNote('zorblax', [
        VocabExportCard(
          card: card(
            'a',
            'Zorblax',
            lemma: 'zorblax',
            sentence: 'The Zorblax arrived.',
          ),
          bookNoteName: 'Odd Book',
        ),
      ], now: now);
      expect(md, isNot(contains('Definitions')));
      expect(md, contains('> The **Zorblax** arrived.'));
    });

    test('markup in the sentence is escaped, the word still bold', () {
      final md = renderVocabNote('note', [
        VocabExportCard(
          card: card(
            'a',
            'note',
            lemma: 'note',
            sentence: '# See [[this]] *note* and `code` <b>, a_b.',
          ),
          bookNoteName: 'B',
        ),
      ], now: now);
      expect(
        md,
        contains(
          r'> \# See \[\[this\]\] \***note**\* and \`code\` \<b>, a\_b.',
        ),
      );
    });

    test(
      'CJK keeps its sentence, and its spaces are dropped as in annotations',
      () {
        final md = renderVocabNote('言葉', [
          VocabExportCard(
            card: card('a', '言葉', lemma: '言葉', sentence: '彼は 言葉 を 選んだ。'),
            bookNoteName: '本',
            location: 'Part 2',
          ),
        ], now: now);
        expect(md, contains('> 彼は**言葉**を選んだ。'));
        expect(md, contains('— [[本]] · Part 2'));
        expect(md, contains('word: "言葉"'));
      },
    );

    test('an empty sentence leaves only the source line', () {
      final md = renderVocabNote('run', [
        VocabExportCard(
          card: card('a', 'ran', sentence: ''),
          bookNoteName: 'Persuasion',
          location: 'Chapter 1',
        ),
      ], now: now);
      expect(md, isNot(contains('> ')));
      expect(md, contains('## Seen in\n\n— [[Persuasion]] · Chapter 1\n'));
    });

    test('a card with no book and no sentence still says the word', () {
      final md = renderVocabNote('run', [
        VocabExportCard(card: card('a', 'ran', bookId: null)),
      ], now: now);
      expect(md, contains('books: []\n'));
      expect(md, contains('_ran_'));
    });

    test('the occurrence is chosen by the text before it', () {
      final md = renderVocabNote('run', [
        VocabExportCard(
          card: card(
            'a',
            'run',
            sentence: 'They run, and we run to the end.',
            prefix: 'the weather, we ran, and we ',
          ),
          bookNoteName: 'B',
        ),
      ], now: now);
      expect(md, contains('> They run, and we **run** to the end.'));
    });

    test('a word inside another word is not bolded', () {
      final md = renderVocabNote('run', [
        VocabExportCard(
          card: card('a', 'run', sentence: 'The rerun was fun.'),
          bookNoteName: 'B',
        ),
      ], now: now);
      expect(md, contains('> The rerun was fun.'));
      expect(md, isNot(contains('**')));
    });

    test('no cards: a note that says so', () {
      final md = renderVocabNote('run', const [], now: now);
      expect(md, contains('_Not saved from any book._'));
      expect(md, isNot(contains('saved:')));
    });

    test('the same input renders the same text', () {
      final cards = [
        VocabExportCard(
          card: card('a', 'ran', sentence: 'He ran.'),
          bookNoteName: 'B',
        ),
      ];
      expect(
        renderVocabNote('run', cards, now: now),
        renderVocabNote('run', cards, now: now),
      );
    });
  });

  group('exportWordFileName', () {
    test('lower-case, safe, .md', () {
      expect(exportWordFileName('Run'), 'run.md');
      expect(exportWordFileName("o'clock"), "o'clock.md");
      expect(exportWordFileName('a/b:c'), 'a b c.md');
      expect(exportWordFileName('c#sharp'), 'c sharp.md');
      expect(exportWordFileName('ice cream'), 'ice cream.md');
    });

    test('Windows device names, dots and empty', () {
      expect(exportWordFileName('con'), 'con_.md');
      expect(exportWordFileName('NUL'), 'nul_.md');
      expect(exportWordFileName('lpt1'), 'lpt1_.md');
      expect(exportWordFileName('end.'), 'end.md');
      expect(exportWordFileName(''), 'Untitled.md');
      expect(exportWordFileName('***'), 'Untitled.md');
    });

    test('long words are cut', () {
      expect(exportWordFileName('x' * 300).length, 120 + 3);
    });
  });

  group('property: any input renders a valid note', () {
    final nasty = [
      '---',
      '--- ',
      '***',
      '# heading',
      '> quote',
      '- item',
      '1. item',
      '[[link]]',
      'a\nb\n---\nc',
      '"quoted" and \\ backslash',
      'tab\there',
      '  line sep',
      'emoji 😀 done',
      '   ',
      '',
      '言葉 を',
      '*',
      '[',
      '#',
    ];

    test('frontmatter is valid and no body line is a bare rule', () {
      for (final s in nasty) {
        for (final w in ['run', '---', 'a"b', '言葉', '#tag', '[x]']) {
          final md = renderVocabNote(w, [
            VocabExportCard(
              card: card('a', w, lemma: w, sentence: s, prefix: s),
              bookNoteName: 'B ---',
              location: s,
            ),
            VocabExportCard(
              card: card(
                'b',
                w,
                lemma: w,
                sentence: '$s $w $s',
                snapshot: VocabSnapshot(
                  senses: [
                    VocabSense(pos: 'noun', gloss: s, synonyms: [s]),
                  ],
                ),
              ),
              bookNoteName: s.isEmpty ? null : 'B',
            ),
          ], now: now);
          final lines = md.split('\n');
          expect(lines.first, '---', reason: 'sentence "$s" word "$w"');
          final close = lines.indexOf('---', 1);
          expect(close, greaterThan(1));
          // Only the two fences are bare rules.
          expect(
            lines.where((l) => l.trim() == '---').length,
            2,
            reason: 'sentence "$s" word "$w"',
          );
          // Frontmatter lines are `key: value` on one line each.
          for (final l in lines.sublist(1, close)) {
            expect(l, matches(RegExp(r'^[a-z_]+: .*$')));
          }
          // No raw line break or separator survives inside a quoted line.
          for (final l in lines.where((l) => l.startsWith('>'))) {
            expect(l.contains('\r'), isFalse);
          }
          expect(md.endsWith('\n'), isTrue);
        }
      }
    });
  });
}
