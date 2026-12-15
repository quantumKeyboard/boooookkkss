import 'dart:math';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

const book = 'b1';

Anchor a(int chapter, int offset) =>
    Anchor(bookId: book, chapter: chapter, offset: offset);

void main() {
  group('rangeWithContext', () {
    const text = 'It is a truth universally acknowledged, that a single man';

    test('quote is the range, prefix and suffix 32 units around it', () {
      final start = text.indexOf('universally');
      final end = start + 'universally acknowledged'.length;
      final r = rangeWithContext(
        bookId: book,
        chapter: 3,
        start: start,
        end: end,
        chapterText: text,
      );
      expect(r.start, a(3, start));
      expect(r.end, a(3, end));
      expect(r.quote, 'universally acknowledged');
      expect(r.prefix, 'It is a truth ');
      expect(r.suffix, ', that a single man');
    });

    test('context is cut at the chapter edges', () {
      final r = rangeWithContext(
        bookId: book,
        chapter: 0,
        start: 0,
        end: text.length,
        chapterText: text,
      );
      expect(r.prefix, '');
      expect(r.suffix, '');
      expect(r.quote, text);
    });

    test('long context is 32 units', () {
      final long = '${'x' * 100}MID${'y' * 100}';
      final r = rangeWithContext(
        bookId: book,
        chapter: 0,
        start: 100,
        end: 103,
        chapterText: long,
      );
      expect(r.prefix, 'x' * contextLength);
      expect(r.suffix, 'y' * contextLength);
    });

    test('a long quote is capped', () {
      final long = 'a' * 5000;
      final r = rangeWithContext(
        bookId: book,
        chapter: 0,
        start: 10,
        end: 4000,
        chapterText: long,
      );
      expect(r.quote!.length, maxQuoteLength);
      expect(r.end.offset, 4000);
    });

    test('a point (bookmark) quotes the text after it', () {
      final long = 'p' * 10 + 'q' * 200;
      final r = rangeWithContext(
        bookId: book,
        chapter: 0,
        start: 10,
        end: 10,
        chapterText: long,
      );
      expect(r.quote, 'q' * pointQuoteLength);
      expect(r.prefix, 'p' * 10);
    });

    test('never splits a surrogate pair at a context edge', () {
      const emoji = '\u{1F600}'; // two code units
      final t = '${emoji * 20}ABC${emoji * 20}';
      final start = 40, end = 43;
      final r = rangeWithContext(
        bookId: book,
        chapter: 0,
        start: start,
        end: end,
        chapterText: t,
      );
      expect(r.quote, 'ABC');
      for (final s in [r.prefix!, r.suffix!]) {
        expect(
          s.runes.every((c) => c != 0xFFFD && (c < 0xD800 || c > 0xDFFF)),
          isTrue,
        );
        expect(s.length.isEven, isTrue);
      }
    });
  });

  group('quoteMatches', () {
    test('equal ignoring whitespace', () {
      final r = TextRange(start: a(0, 0), end: a(0, 5), quote: 'a b\nc');
      expect(quoteMatches(r, 'a  b c'), isTrue);
      expect(quoteMatches(r, 'abc'), isTrue);
      expect(quoteMatches(r, 'abd'), isFalse);
    });
    test('no quote never matches', () {
      final r = TextRange(start: a(0, 0), end: a(0, 5));
      expect(quoteMatches(r, 'abc'), isFalse);
    });
  });

  group('reanchor', () {
    const text =
        'The cat sat on the mat. The dog sat on the log. The cat sat on the hat.';

    TextRange rangeOf(String t, int start, int end, {int chapter = 0}) =>
        rangeWithContext(
          bookId: book,
          chapter: chapter,
          start: start,
          end: end,
          chapterText: t,
        );

    test('a range still in place stays', () {
      final s = text.indexOf('dog');
      final r = rangeOf(text, s, s + 3);
      expect(reanchor(r, chapter: 0, chapterText: text), (
        start: s,
        end: s + 3,
      ));
    });

    test('a short quote whose context agrees nowhere stays lost (T522)', () {
      // "Yes." from a dialogue; the book was edited and "Yes." now appears only in another scene.
      const before =
          'He asked her twice whether she would come. Yes. She would.';
      final s = before.indexOf('Yes.');
      final r = rangeOf(before, s, s + 4);
      const after =
          'Many chapters later the clerk said: Yes. And left at once.';
      expect(reanchor(r, chapter: 0, chapterText: after), isNull);
    });

    test('a short quote with some context agreement still moves', () {
      const before =
          'He asked her twice whether she would come. Yes. She would.';
      final s = before.indexOf('Yes.');
      final r = rangeOf(before, s, s + 4);
      const after =
          'A new opening line. He asked her twice whether she would come. Yes. She would.';
      final ns = after.indexOf('Yes.');
      expect(reanchor(r, chapter: 0, chapterText: after), (
        start: ns,
        end: ns + 4,
      ));
    });

    test('a short quote at the very start of a chapter (no prefix) is judged by its suffix', () {
      const before = 'Yes. She would come after all.';
      final r = rangeOf(before, 0, 4);
      const moved = 'Chapter One. Yes. She would come after all.';
      final ns = moved.indexOf('Yes.');
      expect(reanchor(r, chapter: 0, chapterText: moved), (
        start: ns,
        end: ns + 4,
      ));
    });

    test('a moved quote is found', () {
      final s = text.indexOf('dog');
      final r = rangeOf(text, s, s + 3);
      final moved = 'Preface added here. $text';
      final ns = moved.indexOf('dog');
      expect(reanchor(r, chapter: 0, chapterText: moved), (
        start: ns,
        end: ns + 3,
      ));
    });

    test('prefix and suffix choose between equal quotes', () {
      final second = text.lastIndexOf('The cat sat on the');
      final r = rangeOf(text, second, second + 'The cat sat on the'.length);
      final moved = 'xx $text';
      final expected = moved.lastIndexOf('The cat sat on the');
      expect(reanchor(r, chapter: 0, chapterText: moved), (
        start: expected,
        end: expected + 'The cat sat on the'.length,
      ));
    });

    test('whitespace differences are tolerated', () {
      const t = 'one two three four';
      final s = t.indexOf('two');
      final r = rangeOf(t, s, s + 'two three'.length);
      const changed = 'one two\nthree   four';
      final got = reanchor(r, chapter: 0, chapterText: changed)!;
      expect(changed.substring(got.start, got.end), 'two\nthree');
    });

    test('a quote that is gone gives null', () {
      final s = text.indexOf('dog');
      final r = rangeOf(text, s, s + 3);
      expect(reanchor(r, chapter: 0, chapterText: 'nothing like it'), isNull);
    });

    test('a range without a quote gives null', () {
      expect(
        reanchor(
          TextRange(start: a(0, 1), end: a(0, 2)),
          chapter: 0,
          chapterText: text,
        ),
        isNull,
      );
    });

    test('a bookmark (point) moves with the text after it', () {
      final s = text.indexOf('The dog');
      final r = rangeOf(text, s, s);
      final moved = 'Intro. $text';
      final ns = moved.indexOf('The dog');
      expect(reanchor(r, chapter: 0, chapterText: moved), (start: ns, end: ns));
    });

    test('a long range keeps its length past the capped quote', () {
      final t = List.generate(3000, (i) => 'w${i % 97} ').join();
      final r = rangeOf(t, 100, 2600);
      final moved = 'Some new words. $t';
      final got = reanchor(r, chapter: 0, chapterText: moved)!;
      expect(got.start, 116);
      expect(got.end, 116 + 2500);
    });

    test('property: a quote moved anywhere in a random text is found', () {
      final rnd = Random(42);
      const alphabet = 'abcdefghij ';
      String randomText(int n) => String.fromCharCodes(
        List.generate(
          n,
          (_) => alphabet.codeUnitAt(rnd.nextInt(alphabet.length)),
        ),
      );
      for (var i = 0; i < 300; i++) {
        final t = randomText(400 + rnd.nextInt(400));
        final start = rnd.nextInt(t.length - 40);
        final end = start + 8 + rnd.nextInt(30);
        final r = rangeOf(t, start, end);
        // Insert or remove text before the range.
        final cut = rnd.nextInt(start + 1);
        final insert = randomText(rnd.nextInt(60));
        final drop = rnd.nextBool() ? rnd.nextInt(start - cut + 1) : 0;
        final moved = t.substring(0, cut) + insert + t.substring(cut + drop);
        final shift = insert.length - drop;
        final got = reanchor(r, chapter: 0, chapterText: moved);
        expect(got, isNotNull, reason: 'case $i');
        // The found text is the quote; when it is unique-with-context it is the moved original.
        expect(
          moved.substring(got!.start, got.end),
          t.substring(start, end),
          reason: 'case $i',
        );
        expect(got.start, start + shift, reason: 'case $i');
      }
    });
  });

  group('Annotation', () {
    final created = DateTime.utc(2026, 12, 15);
    Annotation ann(Anchor s, Anchor e) => Annotation(
      id: 'x',
      bookId: book,
      kind: AnnotationKind.highlight,
      range: TextRange(start: s, end: e),
      color: HighlightColor.yellow,
      createdAt: created,
      updatedAt: created,
    );

    test('covers is start-inclusive, end-exclusive, across chapters', () {
      final x = ann(a(2, 10), a(4, 5));
      expect(x.covers(2, 9), isFalse);
      expect(x.covers(2, 10), isTrue);
      expect(x.covers(3, 0), isTrue);
      expect(x.covers(3, 99999), isTrue);
      expect(x.covers(4, 4), isTrue);
      expect(x.covers(4, 5), isFalse);
      expect(x.touchesChapter(3), isTrue);
      expect(x.touchesChapter(5), isFalse);
    });

    test('isPoint, copyWith and value equality', () {
      final p = ann(a(1, 3), a(1, 3));
      expect(p.isPoint, isTrue);
      final q = p.copyWith(note: 'n', kind: AnnotationKind.note);
      expect(q.note, 'n');
      expect(q.kind, AnnotationKind.note);
      expect(q.id, p.id);
      expect(q == p.copyWith(note: 'n', kind: AnnotationKind.note), isTrue);
      expect(q == p, isFalse);
    });

    test('enum names are the stored values', () {
      expect(HighlightColor.values.map((c) => c.name), [
        'yellow',
        'green',
        'blue',
        'pink',
        'purple',
      ]);
      expect(AnnotationKind.values.map((k) => k.name), [
        'highlight',
        'note',
        'bookmark',
      ]);
    });
  });
}
