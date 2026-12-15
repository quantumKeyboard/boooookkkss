import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common/pending_deletes.dart';
import '../library/library_providers.dart';
import '../reader/reader_providers.dart';
import '../annotations/annotations_sheet.dart' show AnnotationFilter;
import 'notes_logic.dart';
import 'vault_logic.dart';

/// The two sections of the Vault.
enum VaultSection { words, notes }

final vaultSectionProvider =
    NotifierProvider<VaultSectionNotifier, VaultSection>(
      VaultSectionNotifier.new,
    );

class VaultSectionNotifier extends Notifier<VaultSection> {
  @override
  VaultSection build() => VaultSection.words;

  void set(VaultSection s) => state = s;
}

/// The Words section's search text.
final vaultQueryProvider = NotifierProvider<VaultQueryNotifier, String>(
  VaultQueryNotifier.new,
);

class VaultQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String q) => state = q;
}

/// The book the Words section is filtered to (null: every book). Book detail's "Vocab from this book" sets it.
final vaultBookFilterProvider =
    NotifierProvider<VaultBookFilterNotifier, String?>(
      VaultBookFilterNotifier.new,
    );

class VaultBookFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? bookId) => state = bookId;
}

/// Every saved word, newest first.
final allVocabProvider = StreamProvider.autoDispose<List<VocabCard>>((
  ref,
) async* {
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.vocab.watchAll().map(
    (l) => [
      for (final c in l)
        if (!hidden.contains(c.id)) c,
    ],
  );
});

/// Book id → title, for the books of this library.
final bookTitlesProvider = Provider.autoDispose<Map<String, String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  return {for (final e in entries) e.book.id: e.book.title ?? 'Untitled'};
});

/// Books whose files are on this device (a saved word's "Open in book" needs one).
final localBookIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  return {
    for (final e in entries)
      if (e.presence == BookPresence.local) e.book.id,
  };
});

/// The cards the Words section shows: [allVocabProvider] through the search and the book filter.
final visibleVocabProvider = Provider.autoDispose<List<VocabCard>>((ref) {
  final cards = ref.watch(allVocabProvider).value ?? const [];
  return filterCards(
    cards,
    query: ref.watch(vaultQueryProvider),
    bookId: ref.watch(vaultBookFilterProvider),
    titles: ref.watch(bookTitlesProvider),
  );
});

/// Every live highlight, note and bookmark of every book, newest first.
final allAnnotationsProvider = StreamProvider.autoDispose<List<Annotation>>((
  ref,
) async* {
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.annotations.watchAll().map(
    (l) => [
      for (final a in l)
        if (!hidden.contains(a.id)) a,
    ],
  );
});

/// The Notes section's chip.
final notesFilterProvider =
    NotifierProvider<NotesFilterNotifier, AnnotationFilter>(
      NotesFilterNotifier.new,
    );

class NotesFilterNotifier extends Notifier<AnnotationFilter> {
  @override
  AnnotationFilter build() => AnnotationFilter.all;

  void set(AnnotationFilter f) => state = f;
}

/// The Notes section's search text.
final notesQueryProvider = NotifierProvider<NotesQueryNotifier, String>(
  NotesQueryNotifier.new,
);

class NotesQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String q) => state = q;
}

/// Book ids whose pages are fixed (a page is the location, not a chapter).
final fixedLayoutBookIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  const fixed = {
    BookFormat.pdf,
    BookFormat.xps,
    BookFormat.cbz,
    BookFormat.image,
  };
  return {
    for (final e in entries)
      if (fixed.contains(e.book.format)) e.book.id,
  };
});

/// The shelf, collection or tag the Notes section is narrowed to ([BookGroup.key]; null: no group).
final notesGroupProvider = NotifierProvider<NotesGroupNotifier, String?>(
  NotesGroupNotifier.new,
);

class NotesGroupNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  /// Choosing another group clears the book chosen under the last one.
  void set(String? key) {
    state = key;
    ref.read(notesBookProvider.notifier).set(null);
  }
}

/// The one book the Notes section is narrowed to (null: every book of the group, or of the library).
final notesBookProvider = NotifierProvider<NotesBookNotifier, String?>(
  NotesBookNotifier.new,
);

class NotesBookNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? bookId) => state = bookId;
}

/// Ids of the books that have at least one highlight, note or bookmark.
final _booksWithNotesProvider = Provider.autoDispose<Set<String>>((ref) {
  return {
    for (final a
        in ref.watch(allAnnotationsProvider).value ?? const <Annotation>[])
      a.bookId,
  };
});

/// The shelves, collections and tags the first dropdown offers (those with a book that has notes).
final notesGroupsProvider = Provider.autoDispose<List<BookGroup>>((ref) {
  return buildBookGroups(
    entries: ref.watch(libraryEntriesProvider).value ?? const [],
    shelves: ref.watch(shelvesProvider),
    collections: ref.watch(collectionsProvider).value ?? const [],
    tags: ref.watch(tagsProvider).value ?? const [],
    booksWithNotes: ref.watch(_booksWithNotesProvider),
  );
});

/// The chosen group, or null when none is chosen (or it is gone).
final notesSelectedGroupProvider = Provider.autoDispose<BookGroup?>((ref) {
  final key = ref.watch(notesGroupProvider);
  if (key == null) return null;
  return ref.watch(notesGroupsProvider).where((g) => g.key == key).firstOrNull;
});

/// What the second dropdown lists: the chosen group's books, else every book that has notes.
final notesBookChoicesProvider =
    Provider.autoDispose<List<({String id, String title})>>((ref) {
      final group = ref.watch(notesSelectedGroupProvider);
      if (group != null) return group.books;
      return booksWithNotesList(
        ref.watch(libraryEntriesProvider).value ?? const [],
        ref.watch(_booksWithNotesProvider),
      );
    });

/// The book chosen in the second dropdown, or null when none is chosen (or it is not among the choices).
final notesSelectedBookProvider = Provider.autoDispose<String?>((ref) {
  final id = ref.watch(notesBookProvider);
  if (id == null) return null;
  return ref.watch(notesBookChoicesProvider).any((b) => b.id == id) ? id : null;
});

/// The books whose notes show: the chosen book, else the chosen group's books, else null (every book).
final notesBookIdsProvider = Provider.autoDispose<Set<String>?>((ref) {
  final book = ref.watch(notesSelectedBookProvider);
  if (book != null) return {book};
  final group = ref.watch(notesSelectedGroupProvider);
  return group == null ? null : {for (final b in group.books) b.id};
});

/// The Notes list: [allAnnotationsProvider] through the book filter, the chip and the search, grouped by book.
final visibleNotesProvider = Provider.autoDispose<List<NoteItem>>((ref) {
  return buildNoteItems(
    ref.watch(allAnnotationsProvider).value ?? const [],
    filter: ref.watch(notesFilterProvider),
    query: ref.watch(notesQueryProvider),
    titles: ref.watch(bookTitlesProvider),
    bookIds: ref.watch(notesBookIdsProvider),
  );
});
