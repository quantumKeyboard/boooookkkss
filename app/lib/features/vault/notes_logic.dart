import 'package:domain/domain.dart';

import '../annotations/annotations_sheet.dart' show AnnotationFilter;
import '../library/library_providers.dart' show ShelfView;

/// What the Notes list shows, in order: a book's heading, then its annotations.
sealed class NoteItem {
  const NoteItem();
}

/// The heading of one book's group.
final class NoteHeader extends NoteItem {
  const NoteHeader({
    required this.bookId,
    required this.title,
    required this.count,
  });

  final String bookId;
  final String title;
  final int count;
}

/// One annotation of the group above it.
final class NoteRow extends NoteItem {
  const NoteRow(this.annotation);

  final Annotation annotation;
}

/// Whether [filter] lets [a] through.
bool filterAccepts(AnnotationFilter filter, Annotation a) => switch (filter) {
  AnnotationFilter.all => true,
  AnnotationFilter.highlights => a.kind == AnnotationKind.highlight,
  AnnotationFilter.notes => a.kind == AnnotationKind.note,
  AnnotationFilter.bookmarks => a.kind == AnnotationKind.bookmark,
};

/// [all] (newest `updatedAt` first, as `watchAll` gives them) through [filter] and the search [query] (every term of it
/// in the quote, the note or the book's title), grouped by book: the group with the newest annotation first, each
/// group in reading order. [titles] maps book ids to titles; a book that is not in the library is "Unknown book".
/// [bookIds] (when given) keeps only those books' annotations.
List<NoteItem> buildNoteItems(
  List<Annotation> all, {
  AnnotationFilter filter = AnnotationFilter.all,
  String query = '',
  Map<String, String> titles = const {},
  Set<String>? bookIds,
}) {
  final terms = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  final groups =
      <String, List<Annotation>>{}; // insertion order = newest group first
  for (final a in all) {
    if (bookIds != null && !bookIds.contains(a.bookId)) continue;
    if (!filterAccepts(filter, a)) continue;
    final title = titles[a.bookId] ?? 'Unknown book';
    if (terms.isNotEmpty) {
      final text = '${a.range.quote ?? ''}\n${a.note ?? ''}\n$title'
          .toLowerCase();
      if (!terms.every(text.contains)) continue;
    }
    (groups[a.bookId] ??= []).add(a);
  }
  final items = <NoteItem>[];
  for (final entry in groups.entries) {
    final list = entry.value
      ..sort((a, b) {
        final s = a.range.start;
        final t = b.range.start;
        final c = s.chapter.compareTo(t.chapter);
        if (c != 0) return c;
        final o = s.offset.compareTo(t.offset);
        return o != 0 ? o : a.createdAt.compareTo(b.createdAt);
      });
    items.add(
      NoteHeader(
        bookId: entry.key,
        title: titles[entry.key] ?? 'Unknown book',
        count: list.length,
      ),
    );
    items.addAll(list.map(NoteRow.new));
  }
  return items;
}

/// What a book group is made of.
enum BookGroupKind { shelf, collection, tag }

/// One shelf, collection or tag and the books in it that have notes, by title: what the Notes section's first dropdown
/// offers and its second dropdown lists.
final class BookGroup {
  const BookGroup({
    required this.kind,
    required this.id,
    required this.title,
    required this.books,
  });

  final BookGroupKind kind;

  /// The shelf's [ShelfView.id], or the collection's or tag's id.
  final String id;
  final String title;

  /// Book id and title, sorted by title.
  final List<({String id, String title})> books;

  /// A string that names the group in a provider.
  String get key => '${kind.name}:$id';
}

/// The shelves, collections and tags that hold at least one book of [booksWithNotes], in that order and by name within
/// each. A book is on a shelf by its folder, in a collection or under a tag by the ids on its entry.
List<BookGroup> buildBookGroups({
  required List<LibraryEntry> entries,
  required List<ShelfView> shelves,
  required List<Collection> collections,
  required List<Tag> tags,
  required Set<String> booksWithNotes,
}) {
  final withNotes = [
    for (final e in entries)
      if (booksWithNotes.contains(e.book.id)) e,
  ];
  String titleOf(LibraryEntry e) => e.book.title ?? 'Untitled';
  BookGroup? group(
    BookGroupKind kind,
    String id,
    String title,
    bool Function(LibraryEntry) inGroup,
  ) {
    final books = [
      for (final e in withNotes)
        if (inGroup(e)) (id: e.book.id, title: titleOf(e)),
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return books.isEmpty
        ? null
        : BookGroup(kind: kind, id: id, title: title, books: books);
  }

  int byName(BookGroup a, BookGroup b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());
  final out = <BookGroup>[];
  for (final s in shelves) {
    final g = group(
      BookGroupKind.shelf,
      s.id,
      s.title,
      (e) =>
          e.rootId == s.key.rootId &&
          (e.book.shelfPath ?? '') == s.key.shelfPath,
    );
    if (g != null) out.add(g);
  }
  final shelfGroups = [...out]..sort(byName);
  out.clear();
  final collectionGroups = [
    for (final c in collections)
      ?group(
        BookGroupKind.collection,
        c.id,
        c.name,
        (e) => e.collectionIds.contains(c.id),
      ),
  ]..sort(byName);
  final tagGroups = [
    for (final t in tags)
      ?group(BookGroupKind.tag, t.id, t.name, (e) => e.tagIds.contains(t.id)),
  ]..sort(byName);
  return [...shelfGroups, ...collectionGroups, ...tagGroups];
}

/// The books of [entries] that have notes, by title.
List<({String id, String title})> booksWithNotesList(
  List<LibraryEntry> entries,
  Set<String> booksWithNotes,
) => [
  for (final e in entries)
    if (booksWithNotes.contains(e.book.id))
      (id: e.book.id, title: e.book.title ?? 'Untitled'),
]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
