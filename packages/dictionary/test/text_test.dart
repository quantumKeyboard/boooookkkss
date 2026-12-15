import 'dart:math';

import 'package:dictionary/dictionary.dart';
import 'package:test/test.dart';

const _pp =
    'It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife. '
    'However little known the feelings or views of such a man may be on his first entering a neighbourhood, this truth is so well fixed in the minds of the surrounding families, that he is considered the rightful property of some one or other of their daughters.\n'
    '"My dear Mr. Bennet," said his lady to him one day, "have you heard that Netherfield Park is let at last?"';

String sentence(String text, String word, {int nth = 0}) {
  var i = -1;
  for (var k = 0; k <= nth; k++) {
    i = text.indexOf(word, i + 1);
  }
  return sentenceAround(text, i, i + word.length);
}

String collapse(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

void main() {
  group('sentenceAround', () {
    test('the first sentence of Pride and Prejudice', () {
      expect(
        sentence(_pp, 'fortune'),
        'It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife.',
      );
    });

    test('the second sentence runs to the line break', () {
      final s = sentence(_pp, 'neighbourhood');
      expect(s, startsWith('However little known'));
      expect(s, endsWith('their daughters.'));
    });

    test('abbreviations and quotes do not end a sentence', () {
      final s = sentence(_pp, 'Netherfield');
      expect(s, startsWith('"My dear Mr. Bennet,"'));
      expect(s, endsWith('is let at last?"'));
    });

    test('initials, e.g. and etc. followed by lowercase', () {
      const t =
          'He met J. R. Smith, i.e. the clerk, in St. Paul. Then he left.';
      expect(
        sentence(t, 'clerk'),
        'He met J. R. Smith, i.e. the clerk, in St. Paul.',
      );
      expect(sentence(t, 'left'), 'Then he left.');
      const u = 'Apples, pears, etc. are fruit. Next sentence here.';
      expect(sentence(u, 'pears'), 'Apples, pears, etc. are fruit.');
    });

    test('word at the very start and very end of the text', () {
      expect(sentence('Hello world. Bye now', 'Hello'), 'Hello world.');
      expect(sentence('Hello world. Bye now', 'now'), 'Bye now');
      expect(sentence('word', 'word'), 'word');
    });

    test('white space is collapsed and trimmed', () {
      expect(
        sentence('One.   Two   three \t  four.  Five.', 'three'),
        'Two three four.',
      );
    });

    test('a line break (a paragraph in chapter text) ends a sentence', () {
      expect(
        sentence('A heading\nthen the text goes on.', 'heading'),
        'A heading',
      );
      expect(
        sentence('A heading\nthen the text goes on.', 'text'),
        'then the text goes on.',
      );
    });

    test('exclamation, question and ellipsis end sentences', () {
      const t = 'Stop! Who goes there? Nobody… Then silence.';
      expect(sentence(t, 'goes'), 'Who goes there?');
      expect(sentence(t, 'Nobody'), 'Nobody…');
      expect(sentence(t, 'silence'), 'Then silence.');
    });

    test('CJK sentence marks end a sentence without a space', () {
      const t = '今天天气很好。我们去公园玩！你呢？';
      expect(
        sentenceAround(t, t.indexOf('公园'), t.indexOf('公园') + 2),
        '我们去公园玩！',
      );
    });

    test('a long sentence is cut near the word, at word boundaries, within 400', () {
      final long =
          '${List.filled(120, 'alpha').join(' ')} TARGET ${List.filled(120, 'omega').join(' ')}.';
      final s = sentence(long, 'TARGET');
      expect(s.length, lessThanOrEqualTo(400));
      expect(s, contains('TARGET'));
      expect(s, startsWith('…'));
      expect(s, endsWith('…'));
      expect(
        s
            .replaceAll('…', '')
            .trim()
            .split(' ')
            .every((w) => w == 'alpha' || w == 'omega' || w == 'TARGET'),
        isTrue,
      );
    });

    test('a long text without spaces (Thai) is cut exactly, never in a surrogate pair', () {
      final t = '${'ก' * 300}😀${'ข' * 300}';
      final i = t.indexOf('😀');
      final s = sentenceAround(t, i, i + 2);
      expect(s.length, lessThanOrEqualTo(400));
      expect(s, contains('😀'));
      for (var k = 0; k < s.length; k++) {
        final c = s.codeUnitAt(k);
        if (c >= 0xD800 && c <= 0xDBFF) {
          expect(
            s.codeUnitAt(k + 1) >= 0xDC00 && s.codeUnitAt(k + 1) <= 0xDFFF,
            isTrue,
          );
        }
      }
    });

    test('out-of-range and reversed offsets are clamped, not thrown', () {
      expect(sentenceAround('Hi there.', -5, 100), 'Hi there.');
      expect(sentenceAround('Hi there.', 5, 2), isNotEmpty);
      expect(sentenceAround('', 0, 0), '');
    });

    test(
      'property: random texts give a bounded result containing the word',
      () {
        final rnd = Random(7);
        const alphabet = [
          'a',
          'b',
          'word',
          'The',
          '. ',
          '! ',
          '? ',
          ', ',
          ' ',
          ' ',
          '\n',
          '”',
          '"',
          'Mr. ',
          '日本。',
          'ก',
          '😀',
          '…',
        ];
        for (var n = 0; n < 400; n++) {
          final text = List.generate(
            rnd.nextInt(200) + 1,
            (_) => alphabet[rnd.nextInt(alphabet.length)],
          ).join();
          var a = rnd.nextInt(text.length);
          var b = min(text.length, a + 1 + rnd.nextInt(12));
          // keep surrogate pairs whole, as real offsets are
          bool low(int i) =>
              i < text.length &&
              text.codeUnitAt(i) >= 0xDC00 &&
              text.codeUnitAt(i) <= 0xDFFF;
          if (low(a)) a--;
          if (low(b)) b++;
          final s = sentenceAround(text, a, b);
          expect(s.length, lessThanOrEqualTo(400), reason: text);
          final w = collapse(text.substring(a, b));
          if (w.isNotEmpty) expect(s, contains(w), reason: '"$text" [$a,$b)');
        }
      },
    );
  });

  group('wordSpans', () {
    List<String> words(String t) => [
      for (final s in wordSpans(t)) t.substring(s.start, s.end),
    ];

    test('plain text, apostrophes and hyphens inside words', () {
      expect(words("It's a well-known fact, isn’t it?"), [
        "It's",
        'a',
        'well-known',
        'fact',
        'isn’t',
        'it',
      ]);
    });

    test('edge punctuation and digits are not part of words', () {
      expect(words('"Hello," 42 -dash- \'quote\' x2y'), [
        'Hello',
        'dash',
        'quote',
        'x',
        'y',
      ]);
    });

    test('accents, other scripts and emoji', () {
      expect(words('café naïve Привет 日本語 😀 ok'), [
        'café',
        'naïve',
        'Привет',
        '日本語',
        'ok',
      ]);
    });

    test('Thai and zero-width spaces', () {
      final t = 'สวัสดี​ครับ';
      expect(words(t), ['สวัสดี', 'ครับ']);
    });

    test('empty text', () => expect(wordSpans(''), isEmpty));

    test('property: spans are ordered, disjoint, in range and start and end on letters', () {
      final rnd = Random(3);
      const parts = [
        'a',
        'Z',
        'é',
        '日',
        'ก',
        "'",
        '’',
        '-',
        ' ',
        '\n',
        '1',
        '.',
        '😀',
        '​',
        '́',
      ];
      final letter = RegExp(r'^[\p{L}\p{M}]$', unicode: true);
      for (var n = 0; n < 300; n++) {
        final t = List.generate(
          rnd.nextInt(80),
          (_) => parts[rnd.nextInt(parts.length)],
        ).join();
        var last = 0;
        for (final s in wordSpans(t)) {
          expect(s.start, greaterThanOrEqualTo(last), reason: t);
          expect(s.end, greaterThan(s.start));
          expect(s.end, lessThanOrEqualTo(t.length));
          last = s.end;
          expect(
            letter.hasMatch(
              String.fromCharCode(
                t.runes.elementAt(t.substring(0, s.start).runes.length),
              ),
            ),
            isTrue,
            reason: t,
          );
          expect(
            letter.hasMatch(
              t.substring(s.start, s.end).runes.map(String.fromCharCode).last,
            ),
            isTrue,
            reason: t,
          );
        }
      }
    });
  });
}
