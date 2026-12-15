import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  const snapshot = VocabSnapshot(
    senses: [
      VocabSense(
        pos: 'verb',
        gloss: 'move fast by using one\'s feet',
        synonyms: ['sprint', 'dash'],
      ),
      VocabSense(pos: 'noun', gloss: 'a score in baseball', synonyms: []),
    ],
  );

  group('VocabSnapshot', () {
    test('JSON round trip keeps everything', () {
      final again = VocabSnapshot.fromJsonString(snapshot.toJsonString());
      expect(again, snapshot);
      expect(again.senses.first.synonyms, ['sprint', 'dash']);
      expect(again.hashCode, snapshot.hashCode);
    });

    test('equality is by value', () {
      expect(snapshot == const VocabSnapshot(senses: []), isFalse);
      expect(
        const VocabSense(pos: 'noun', gloss: 'g', synonyms: ['a']),
        const VocabSense(pos: 'noun', gloss: 'g', synonyms: ['a']),
      );
      expect(
        const VocabSense(pos: 'noun', gloss: 'g', synonyms: ['a']) ==
            const VocabSense(pos: 'noun', gloss: 'g', synonyms: ['b']),
        isFalse,
      );
    });

    test('a damaged or empty JSON string reads as no senses, not a crash', () {
      expect(VocabSnapshot.tryParse('not json'), isNull);
      expect(VocabSnapshot.tryParse(null), isNull);
      expect(VocabSnapshot.tryParse(''), isNull);
      expect(VocabSnapshot.tryParse('{"senses": 3}'), isNull);
    });

    test('unknown keys are ignored (a later version added fields)', () {
      final s = VocabSnapshot.tryParse(
        '{"senses":[{"pos":"noun","gloss":"g","synonyms":[],"extra":1}],"x":2}',
      );
      expect(s!.senses.single.gloss, 'g');
    });
  });

  group('VocabCard', () {
    final range = TextRange(
      start: const Anchor(bookId: 'b', chapter: 2, offset: 10),
      end: const Anchor(bookId: 'b', chapter: 2, offset: 17),
      quote: 'Running',
    );
    final card = VocabCard(
      id: 'v1',
      word: 'Running',
      lemma: 'run',
      bookId: 'b',
      range: range,
      sentence: 'Running late again.',
      snapshot: snapshot,
      createdAt: DateTime.utc(2026, 12, 15),
    );

    test('holds what the card shows and where it came from', () {
      expect(card.lemma, 'run');
      expect(card.range!.start.offset, 10);
      expect(card.snapshot!.senses.first.pos, 'verb');
    });

    test('equality is by id and content', () {
      final same = VocabCard(
        id: 'v1',
        word: 'Running',
        lemma: 'run',
        bookId: 'b',
        range: range,
        sentence: 'Running late again.',
        snapshot: snapshot,
        createdAt: DateTime.utc(2026, 12, 15),
      );
      expect(card, same);
      expect(card.hashCode, same.hashCode);
      expect(card == card.copyWith(sentence: 'other'), isFalse);
    });

    test('a card from a lookup without a book has no range', () {
      final c = VocabCard(
        id: 'v2',
        word: 'serendipity',
        lemma: 'serendipity',
        createdAt: DateTime.utc(2026, 12, 15),
      );
      expect(c.bookId, isNull);
      expect(c.range, isNull);
      expect(c.snapshot, isNull);
    });
  });
}
