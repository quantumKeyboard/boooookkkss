import 'dart:math';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

Anchor _randomAnchor(Random r) => Anchor(
  bookId: 'book${r.nextInt(2)}',
  chapter: r.nextInt(4),
  offset: r.nextInt(6),
);

void main() {
  group('Anchor ordering', () {
    test('orders by chapter first, then by offset', () {
      const a = Anchor(bookId: 'b', chapter: 1, offset: 900);
      const b = Anchor(bookId: 'b', chapter: 2, offset: 0);
      const c = Anchor(bookId: 'b', chapter: 2, offset: 5);
      final sorted = [c, b, a]..sort();
      expect(sorted, [a, b, c]);
      expect(a.compareTo(b), lessThan(0));
      expect(c.compareTo(b), greaterThan(0));
    });

    test('property: sort order matches (chapter, offset) and is a total '
        'order consistent with ==', () {
      final r = Random(101);
      for (var i = 0; i < 2000; i++) {
        final x = _randomAnchor(r);
        final y = _randomAnchor(r);
        final z = _randomAnchor(r);
        final xy = x.compareTo(y);
        // Antisymmetry.
        expect(xy.sign, -y.compareTo(x).sign);
        // Chapter dominates, then offset.
        if (x.chapter != y.chapter) {
          expect(xy.sign, (x.chapter - y.chapter).sign);
        } else if (x.offset != y.offset) {
          expect(xy.sign, (x.offset - y.offset).sign);
        }
        // compareTo == 0 exactly when the anchors are equal.
        expect(xy == 0, x == y);
        // Transitivity.
        if (xy <= 0 && y.compareTo(z) <= 0) {
          expect(x.compareTo(z), lessThanOrEqualTo(0));
        }
      }
    });
  });

  group('Anchor value semantics', () {
    test('equal fields give equal anchors and equal hash codes', () {
      const a = Anchor(bookId: 'b', chapter: 3, offset: 7);
      final b = Anchor(bookId: 'b', chapter: 3, offset: 7);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('any differing field makes anchors unequal', () {
      const a = Anchor(bookId: 'b', chapter: 3, offset: 7);
      expect(a, isNot(const Anchor(bookId: 'c', chapter: 3, offset: 7)));
      expect(a, isNot(const Anchor(bookId: 'b', chapter: 4, offset: 7)));
      expect(a, isNot(const Anchor(bookId: 'b', chapter: 3, offset: 8)));
    });

    test('toString names every field', () {
      expect(
        const Anchor(bookId: 'bk', chapter: 3, offset: 7).toString(),
        'Anchor(bookId: bk, chapter: 3, offset: 7)',
      );
    });
  });
}
