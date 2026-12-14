import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_sections.dart';
import 'package:flutter_test/flutter_test.dart';

import 'library_harness.dart';

void main() {
  final fiction = shelf('Fiction', 2);
  final poetry = shelf('Poetry', 1);
  final root = shelf('', 1, title: 'Books');

  test('Currently Reading first (last read first), then shelves by title', () {
    final sections = buildSections(
      entries: [
        entry(
          'a',
          'Emma',
          shelf: 'Fiction',
          percent: 0.2,
          lastReadAt: DateTime.utc(2026, 1, 1),
        ),
        entry(
          'b',
          'Dune',
          shelf: 'Fiction',
          percent: 0.9,
          lastReadAt: DateTime.utc(2026, 3, 1),
        ),
        entry('c', 'Odes', shelf: 'Poetry'),
        entry('d', 'Top', shelf: ''),
      ],
      shelves: [root, fiction, poetry],
    );
    expect(sections.map((s) => s.title), [
      'Currently Reading',
      'Books',
      'Fiction',
      'Poetry',
    ]);
    expect(sections.first.currentlyReading, isTrue);
    expect(sections.first.entries.map((e) => e.book.id), ['b', 'a']);
    expect(sections[2].entries.map((e) => e.book.title), ['Dune', 'Emma']);
  });

  test('not started and finished books are not Currently Reading', () {
    final sections = buildSections(
      entries: [
        entry('a', 'A', shelf: 'Fiction', percent: 0),
        entry('b', 'B', shelf: 'Fiction', percent: 1),
        entry('c', 'C', shelf: 'Fiction'),
      ],
      shelves: [fiction],
    );
    expect(sections.map((s) => s.id), [fiction.id]);
  });

  test('picker-opened books get an "Opened files" section last', () {
    final sections = buildSections(
      entries: [
        entry('a', 'A', shelf: 'Fiction'),
        entry(
          'z',
          'Zed',
          rootId: null,
          percent: 0.5,
          lastReadAt: DateTime.utc(2026),
        ),
      ],
      shelves: [fiction],
    );
    expect(sections.map((s) => s.title), [
      'Currently Reading',
      'Fiction',
      'Opened files',
    ]);
  });

  test('empty sections are left out', () {
    expect(buildSections(entries: const [], shelves: [fiction]), isEmpty);
    expect(
      buildSections(
        entries: [entry('a', 'A', shelf: 'Poetry')],
        shelves: [fiction, poetry],
      ).map((s) => s.title),
      ['Poetry'],
    );
  });

  test('a shelf filter shows that section only', () {
    final sections = buildSections(
      entries: [
        entry('a', 'A', shelf: 'Fiction', percent: 0.5),
        entry('c', 'C', shelf: 'Poetry'),
      ],
      shelves: [fiction, poetry],
      filter: LibraryFilterState(shelfId: poetry.id),
    );
    expect(sections.map((s) => s.title), ['Poetry']);
  });

  test('tag and collection filters narrow every section', () {
    final entries = [
      entry('a', 'A', shelf: 'Fiction', percent: 0.5, tagIds: {'t'}),
      entry('b', 'B', shelf: 'Fiction', collectionIds: {'c'}),
      entry('c', 'C', shelf: 'Poetry', tagIds: {'t'}, collectionIds: {'c'}),
    ];
    List<String> ids(LibraryFilterState f) => [
      for (final s in buildSections(
        entries: entries,
        shelves: [fiction, poetry],
        filter: f,
      ))
        for (final e in s.entries)
          '${s.id.length > 7 ? s.title : s.id}:${e.book.id}',
    ];
    expect(ids(const LibraryFilterState(tagId: 't')), [
      'reading:a',
      'Fiction:a',
      'Poetry:c',
    ]);
    expect(ids(const LibraryFilterState(collectionId: 'c')), [
      'Fiction:b',
      'Poetry:c',
    ]);
    expect(ids(const LibraryFilterState(tagId: 't', collectionId: 'c')), [
      'Poetry:c',
    ]);
  });
}
