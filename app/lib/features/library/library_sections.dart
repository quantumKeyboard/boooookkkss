import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';

import 'library_providers.dart';

/// One heading and the books under it.
@immutable
final class LibrarySection {
  const LibrarySection({
    required this.id,
    required this.title,
    required this.entries,
    this.currentlyReading = false,
  });

  /// `reading`, `opened`, or the shelf's [ShelfView.id].
  final String id;
  final String title;
  final List<LibraryEntry> entries;
  final bool currentlyReading;

  static const readingId = 'reading';
  static const openedId = 'opened';
}

String _sortKey(LibraryEntry e) => (e.book.title ?? '').toLowerCase();

/// The Library's sections for [entries]: **Currently Reading** (started, not finished; last read first), then
/// one per shelf in [shelves] order, then "Opened files" (books opened with the picker, in no root). [filter]
/// narrows every section; a shelf filter shows that one section only. Empty sections are left out.
List<LibrarySection> buildSections({
  required List<LibraryEntry> entries,
  required List<ShelfView> shelves,
  LibraryFilterState filter = const LibraryFilterState(),
}) {
  bool keep(LibraryEntry e) =>
      (filter.tagId == null || e.tagIds.contains(filter.tagId)) &&
      (filter.collectionId == null ||
          e.collectionIds.contains(filter.collectionId));
  final shown = entries.where(keep).toList();
  final sections = <LibrarySection>[];

  if (filter.shelfId == null) {
    final reading = shown.where((e) => e.inProgress).toList()
      ..sort(
        (a, b) => (b.lastReadAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.lastReadAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    if (reading.isNotEmpty) {
      sections.add(
        LibrarySection(
          id: LibrarySection.readingId,
          title: 'Currently Reading',
          entries: reading,
          currentlyReading: true,
        ),
      );
    }
  }

  for (final shelf in shelves) {
    if (filter.shelfId != null && filter.shelfId != shelf.id) continue;
    final books =
        shown
            .where(
              (e) =>
                  e.rootId == shelf.key.rootId &&
                  (e.book.shelfPath ?? '') == shelf.key.shelfPath,
            )
            .toList()
          ..sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));
    if (books.isNotEmpty) {
      sections.add(
        LibrarySection(id: shelf.id, title: shelf.title, entries: books),
      );
    }
  }

  if (filter.shelfId == null) {
    final opened = shown.where((e) => e.rootId == null).toList()
      ..sort((a, b) => _sortKey(a).compareTo(_sortKey(b)));
    if (opened.isNotEmpty) {
      sections.add(
        LibrarySection(
          id: LibrarySection.openedId,
          title: 'Opened files',
          entries: opened,
        ),
      );
    }
  }
  return sections;
}
