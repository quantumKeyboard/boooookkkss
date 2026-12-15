import 'package:domain/domain.dart';

import '../annotations/annotations_sheet.dart' show AnnotationFilter;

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
List<NoteItem> buildNoteItems(
  List<Annotation> all, {
  AnnotationFilter filter = AnnotationFilter.all,
  String query = '',
  Map<String, String> titles = const {},
}) {
  final terms = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  final groups =
      <String, List<Annotation>>{}; // insertion order = newest group first
  for (final a in all) {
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
