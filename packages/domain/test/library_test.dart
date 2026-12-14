import 'package:domain/domain.dart';
import 'package:test/test.dart';

ShelfKey _k(String root, String path, [String rootName = 'Books']) =>
    ShelfKey(rootId: root, shelfPath: path, rootName: rootName);

void main() {
  group('shelfTitles', () {
    test('a unique folder is its own name', () {
      final a = _k('r', 'Fiction/Classics');
      final b = _k('r', 'Science');
      final t = shelfTitles([a, b]);
      expect(t[a], 'Classics');
      expect(t[b], 'Science');
    });

    test('the root shelf is the root name', () {
      final root = _k('r', '', 'My Books');
      expect(shelfTitles([root])[root], 'My Books');
    });

    test('a collision shows the parent path', () {
      final a = _k('r', 'Fiction/Classics');
      final b = _k('r', 'Poetry/Classics');
      final c = _k('r', 'Science');
      final t = shelfTitles([a, b, c]);
      expect(t[a], 'Fiction / Classics');
      expect(t[b], 'Poetry / Classics');
      expect(t[c], 'Science');
    });

    test('ancestors are added until the titles differ', () {
      final a = _k('r', 'A/X/Old');
      final b = _k('r', 'B/X/Old');
      final t = shelfTitles([a, b]);
      expect(t[a], 'A / X / Old');
      expect(t[b], 'B / X / Old');
    });

    test('a shelf deeper than its twin is the one that extends', () {
      final a = _k('r', 'Classics');
      final b = _k('r', 'Fiction/Classics');
      final t = shelfTitles([a, b]);
      expect(t[a], 'Classics');
      expect(t[b], 'Fiction / Classics');
      expect(t.values.toSet(), hasLength(2));
    });

    test('the same path under two roots gets the root name in front', () {
      final a = _k('r1', 'Fiction', 'Laptop');
      final b = _k('r2', 'Fiction', 'Phone');
      final t = shelfTitles([a, b]);
      expect(t[a], 'Laptop / Fiction');
      expect(t[b], 'Phone / Fiction');
    });

    test('titles are unique even for identical roots', () {
      final a = _k('r1', 'Fiction');
      final b = _k('r2', 'Fiction');
      final c = _k('r3', 'Fiction');
      final t = shelfTitles([a, b, c]);
      expect(t.values.map((s) => s.toLowerCase()).toSet(), hasLength(3));
    });

    test('collisions ignore case', () {
      final a = _k('r', 'x/classics');
      final b = _k('r', 'y/Classics');
      final t = shelfTitles([a, b]);
      expect(t.values.toSet(), hasLength(2));
      expect(t[a], contains('/'));
    });

    test('property: titles are always unique and keep every shelf', () {
      final paths = [
        'a',
        'a/b',
        'b/a',
        'c/a/b',
        'a/b/c',
        'x/a',
        '',
        'b',
        'z/b',
      ];
      final keys = [
        for (final r in ['r1', 'r2'])
          for (final p in paths) _k(r, p, 'Root'),
      ];
      final t = shelfTitles(keys);
      expect(t, hasLength(keys.length));
      expect(
        t.values.map((s) => s.toLowerCase()).toSet(),
        hasLength(keys.length),
      );
    });
  });

  test('compareShelfTitles is case-insensitive and total', () {
    final titles = ['b', 'A', 'a', 'B', 'c'];
    titles.sort(compareShelfTitles);
    expect(titles, ['A', 'a', 'B', 'b', 'c']);
    expect(compareShelfTitles('a', 'a'), 0);
  });

  test('ShelfKey equality ignores the root name', () {
    expect(_k('r', 'a', 'One'), _k('r', 'a', 'Two'));
    expect(_k('r', 'a').hashCode, _k('r', 'a', 'Other').hashCode);
    expect(_k('r', 'a'), isNot(_k('r', 'b')));
  });

  test('Book keeps Phase 3 call sites and carries library fields', () {
    final added = DateTime.utc(2026);
    final plain = Book(
      id: 'i',
      partialHash: 'h',
      format: BookFormat.epub,
      addedAt: added,
    );
    expect(plain.hasTextLayer, isTrue);
    expect(plain.shelfPath, isNull);
    final full = Book(
      id: 'i',
      partialHash: 'h',
      format: BookFormat.epub,
      addedAt: added,
      shelfPath: 'Fiction',
      coverPath: 'h.jpg',
      dominantColor: 0xFF112233,
      hasTextLayer: false,
    );
    expect(full, isNot(plain));
    expect(full.coverPath, 'h.jpg');
  });

  test('LibraryEntry.inProgress excludes 0 and 1', () {
    LibraryEntry e(double? p) => LibraryEntry(
      book: Book(
        id: 'i',
        partialHash: 'h',
        format: BookFormat.pdf,
        addedAt: DateTime.utc(2026),
      ),
      presence: BookPresence.local,
      percent: p,
    );
    expect(e(null).inProgress, isFalse);
    expect(e(0).inProgress, isFalse);
    expect(e(0.4).inProgress, isTrue);
    expect(e(1).inProgress, isFalse);
  });

  test('WatchedRoot has value equality', () {
    final t = DateTime.utc(2026);
    WatchedRoot r(String p) => WatchedRoot(
      id: 'r',
      kind: RootKind.folder,
      path: p,
      displayName: 'Books',
      addedAt: t,
    );
    expect(r('/a'), r('/a'));
    expect(r('/a'), isNot(r('/b')));
  });
}
