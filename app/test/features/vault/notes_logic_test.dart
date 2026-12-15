import 'package:boooookkkss/features/annotations/annotations_sheet.dart'
    show AnnotationFilter;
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

  test('nothing in, nothing out', () {
    expect(buildNoteItems(const []), isEmpty);
  });
}
