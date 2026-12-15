import 'package:boooookkkss/features/annotations/annotations_sheet.dart'
    show AnnotationFilter;
import 'package:boooookkkss/features/library/library_providers.dart'
    show ShelfView;
import 'package:boooookkkss/features/vault/notes_logic.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

Annotation ann(
  String id,
  String bookId, {
  AnnotationKind kind = AnnotationKind.highlight,
  String? quote,
  String? note,
  int chapter = 0,
  int offset = 0,
  int minute = 0,
}) => Annotation(
  id: id,
  bookId: bookId,
  kind: kind,
  range: TextRange(
    start: Anchor(bookId: bookId, chapter: chapter, offset: offset),
    end: Anchor(
      bookId: bookId,
      chapter: chapter,
      offset: kind == AnnotationKind.bookmark ? offset : offset + 3,
    ),
    quote: quote,
  ),
  color: HighlightColor.yellow,
  note: note,
  createdAt: DateTime.utc(2026, 12, 1, 0, minute),
  updatedAt: DateTime.utc(2026, 12, 1, 0, minute),
);

String shape(List<NoteItem> items) => [
  for (final i in items)
    switch (i) {
      NoteHeader(:final title, :final count) => '#$title($count)',
      NoteRow(:final annotation) => annotation.id,
    },
].join(' ');

void main() {
  const titles = {'b1': 'Persuasion', 'b2': 'Emma'};
  // As watchAll gives them: newest first.
  final all = [
    ann('e2', 'b2', quote: 'a quiet garden', minute: 9, chapter: 3),
    ann('p2', 'b1', quote: 'second in the book', minute: 8, chapter: 5),
    ann(
      'p1',
      'b1',
      kind: AnnotationKind.note,
      quote: 'first in the book',
      note: 'remember this',
      minute: 7,
      chapter: 1,
    ),
    ann('pb', 'b1', kind: AnnotationKind.bookmark, minute: 6, chapter: 2),
    ann('x1', 'gone', quote: 'orphan', minute: 5),
  ];

  test('grouped by book, the newest group first, each in reading order', () {
    expect(
      shape(buildNoteItems(all, titles: titles)),
      '#Emma(1) e2 #Persuasion(3) p1 pb p2 #Unknown book(1) x1',
    );
  });

  test('the chips keep one kind, and empty groups vanish', () {
    String f(AnnotationFilter k) =>
        shape(buildNoteItems(all, filter: k, titles: titles));
    expect(f(AnnotationFilter.notes), '#Persuasion(1) p1');
    expect(f(AnnotationFilter.bookmarks), '#Persuasion(1) pb');
    expect(
      f(AnnotationFilter.highlights),
      '#Emma(1) e2 #Persuasion(1) p2 #Unknown book(1) x1',
    );
  });

  test('search looks in the quote, the note and the book title', () {
    String q(String s) => shape(buildNoteItems(all, query: s, titles: titles));
    expect(q('garden'), '#Emma(1) e2');
    expect(q('REMEMBER'), '#Persuasion(1) p1');
    expect(q('emma'), '#Emma(1) e2');
    expect(q('persuasion book'), '#Persuasion(2) p1 p2');
    expect(q('nothing at all'), '');
  });

  test('search and chip combine', () {
    expect(
      shape(
        buildNoteItems(
          all,
          query: 'persuasion',
          filter: AnnotationFilter.notes,
          titles: titles,
        ),
      ),
      '#Persuasion(1) p1',
    );
  });

  test('bookIds keeps only those books', () {
    expect(
      shape(buildNoteItems(all, titles: titles, bookIds: {'b2'})),
      '#Emma(1) e2',
    );
    expect(
      shape(buildNoteItems(all, titles: titles, bookIds: {'b1', 'b2'})),
      '#Emma(1) e2 #Persuasion(3) p1 pb p2',
    );
    expect(buildNoteItems(all, titles: titles, bookIds: <String>{}), isEmpty);
  });

  group('book groups', () {
    LibraryEntry entry(
      String id,
      String title, {
      String? root,
      String? shelf,
      Set<String> tags = const {},
      Set<String> collections = const {},
    }) => LibraryEntry(
      book: Book(
        id: id,
        partialHash: id,
        format: BookFormat.epub,
        addedAt: DateTime.utc(2026),
        title: title,
        shelfPath: shelf,
      ),
      presence: BookPresence.local,
      rootId: root,
      tagIds: tags,
      collectionIds: collections,
    );

    ShelfView shelfView(String root, String path, String title) => ShelfView(
      ShelfKey(rootId: root, shelfPath: path, rootName: 'Books'),
      title,
      1,
    );

    final entries = [
      entry('b1', 'Persuasion', root: 'r', shelf: 'Fiction', tags: {'t1'}),
      entry('b2', 'emma', root: 'r', shelf: 'Fiction', collections: {'c1'}),
      entry('b3', 'Dune', root: 'r', shelf: 'SciFi', tags: {'t1'}),
      entry('b4', 'No notes', root: 'r', shelf: 'Fiction', tags: {'t1'}),
      entry('b5', 'Opened file'),
    ];
    final shelves = [
      shelfView('r', 'SciFi', 'SciFi'),
      shelfView('r', 'Fiction', 'Fiction'),
      shelfView('r', 'Empty', 'Empty'),
    ];
    const collections = [
      Collection(id: 'c1', name: 'Favourites'),
      Collection(id: 'c2', name: 'Unused'),
    ];
    const tags = [Tag(id: 't1', name: 'classic'), Tag(id: 't2', name: 'zzz')];

    String describe(List<BookGroup> gs) => gs
        .map(
          (g) =>
              '${g.key}=${g.title}[${g.books.map((b) => b.title).join(',')}]',
        )
        .join(' ');

    test('shelves, collections, tags; only books with notes; by title', () {
      final groups = buildBookGroups(
        entries: entries,
        shelves: shelves,
        collections: collections,
        tags: tags,
        booksWithNotes: {'b1', 'b2', 'b3', 'b5'},
      );
      expect(
        describe(groups),
        'shelf:r|Fiction=Fiction[emma,Persuasion] '
        'shelf:r|SciFi=SciFi[Dune] '
        'collection:c1=Favourites[emma] '
        'tag:t1=classic[Dune,Persuasion]',
      );
    });

    test('a group with no book that has notes is left out', () {
      final groups = buildBookGroups(
        entries: entries,
        shelves: shelves,
        collections: collections,
        tags: tags,
        booksWithNotes: {'b3'},
      );
      expect(
        describe(groups),
        'shelf:r|SciFi=SciFi[Dune] tag:t1=classic[Dune]',
      );
    });

    test('books with notes, by title, including a book in no group', () {
      expect(
        booksWithNotesList(entries, {'b5', 'b1', 'b2'}).map((b) => b.title),
        ['emma', 'Opened file', 'Persuasion'],
      );
    });
  });

  test('nothing in, nothing out', () {
    expect(buildNoteItems(const []), isEmpty);
  });
}
