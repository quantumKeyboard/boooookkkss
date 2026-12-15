import 'package:domain/domain.dart';

/// Books the app has seen. Phase 3 fills it when a book is opened by path; Phase 4's indexer reuses the rows by
/// partialHash.
abstract interface class BooksRepo {
  /// Upsert by [partialHash]: a new book gets a UUIDv7 id. Sets `lastOpenedAt` to now and the device-local
  /// `book_files` row. [title] and [author] are written only when non-null.
  Future<Book> ensureOpened({
    required String partialHash,
    required BookFormat format,
    required String localPath,
    required int sizeBytes,
    String? title,
    String? author,
  });

  Future<Book?> byId(String id);
  Future<String?> localPath(String bookId);

  /// Removes a book from the library (T727): a `books` tombstone (the user's file is never touched), its collection and
  /// tag links tombstoned, and its device-local derived rows (layout cache, chapter lengths) dropped. Progress, the
  /// `book_files` row, annotations, vocabulary and sessions stay, unless [alsoNotes]: then its annotations and sessions
  /// are tombstoned too. A rescan never brings a removed book back; only [ensureOpened] (the owner opening the file
  /// again) does.
  Future<void> remove(String bookId, {bool alsoNotes = false});

  /// Opened books, most recently opened first.
  Stream<List<Book>> watchRecent({int limit = 12});

  /// Book id → title for every book that has one, removed (tombstoned) books included, so history such as the Stats
  /// page can still name a book the owner removed from the library (T730).
  Stream<Map<String, String>> watchTitles();
}

/// One reading position per book.
abstract interface class ProgressRepo {
  Future<BookProgress?> get(String bookId);
  Stream<BookProgress?> watch(String bookId);
  Future<void> save(BookProgress progress);

  /// The percent read of every book that has a progress row, removed books included, so "Books finished" does not
  /// shrink when a finished book leaves the library (T730).
  Stream<List<double>> watchAllPercents();
}

/// Key → string settings (JSON where structured).
abstract interface class SettingsRepo {
  Future<String?> get(String key);
  Stream<String?> watch(String key);
  Future<void> put(String key, String value);
}

/// Device-local page-offset tables, keyed by (bookId, signature, chapter). Never synced.
abstract interface class LayoutCacheRepo {
  Future<ChapterPages?> get({
    required String bookId,
    required String signature,
    required int chapter,
  });

  Future<void> put({
    required String bookId,
    required String signature,
    required ChapterPages pages,
  });

  /// Keeps the [keep] most recently written signatures of the book; deletes the rest.
  Future<void> prune({required String bookId, int keep = 3});
}

/// The library: watched roots, what the indexer found, and the rows the Library screen shows (Phase 4).
abstract interface class LibraryRepo {
  // ---- roots (device-local)
  Future<WatchedRoot> addRoot({
    required RootKind kind,
    required String path,
    String? uri,
    required String displayName,
  });

  /// Drops the root row; its books' files become `presence = cloud` and lose their root. Deletes no book row.
  Future<void> removeRoot(String rootId);
  Stream<List<WatchedRoot>> watchRoots();
  Future<List<WatchedRoot>> roots();

  // ---- indexing
  /// Every file row of the root, for the indexer's diff.
  Future<List<IndexedFile>> filesOfRoot(String rootId);

  /// The file row of the book with this hash, from any root; null when this device has none.
  Future<IndexedFile?> fileByHash(String partialHash);

  /// Upsert by `partialHash`: a new hash gets a UUIDv7 id and `addedAt` now; a known one keeps its id (a move).
  /// Updates shelfPath, hasTextLayer, cover and colour (when given) and the device-local file row (path, size,
  /// mtime, root, presence local). A non-null title/author fills only a stored null.
  Future<Book> upsertIndexed(IndexedBook b);

  /// Presence → cloud for these books (their file left the root).
  Future<void> markGone(Iterable<String> bookIds);

  /// A moved or touched file whose hash is already known: new path, shelf, size, mtime, root; presence local.
  Future<void> touchFile({
    required String bookId,
    required String localPath,
    required String? shelfPath,
    required int sizeBytes,
    required int mtimeMs,
    required String rootId,
  });

  // ---- reading
  /// Every non-deleted book with its progress, presence and tag/collection ids.
  Stream<List<LibraryEntry>> watchEntries();

  /// One row per (root, shelfPath) that holds books, with the count.
  Stream<List<ShelfCount>> watchShelves();
}

/// Curated, cross-shelf groups of books. Deletes are tombstones.
abstract interface class CollectionsRepo {
  Future<Collection> create(String name);
  Future<void> rename(String id, String name);

  /// Tombstones the collection and its links.
  Future<void> delete(String id);
  Future<void> add(String collectionId, String bookId);
  Future<void> remove(String collectionId, String bookId);

  /// By name, case-insensitive.
  Stream<List<Collection>> watchAll();
}

/// Free labels on books. Deletes are tombstones.
abstract interface class TagsRepo {
  /// An existing tag with the same name (case-insensitive) is returned instead of a duplicate.
  Future<Tag> create(String name);

  /// Tombstones the tag and its links.
  Future<void> delete(String id);
  Future<void> attach(String tagId, String bookId);
  Future<void> detach(String tagId, String bookId);
  Stream<List<Tag>> watchAll();
}

/// Highlights, notes and bookmarks (docs/modules/annotations.md). Deletes are tombstones.
abstract interface class AnnotationsRepo {
  /// A new annotation (UUIDv7 id, createdAt = updatedAt = now).
  Future<Annotation> add({
    required String bookId,
    required AnnotationKind kind,
    required TextRange range,
    HighlightColor color = HighlightColor.yellow,
    String? note,
  });

  /// Writes [a]'s kind, range, colour and note; updatedAt becomes now.
  Future<void> update(Annotation a);

  /// Tombstones the annotation.
  Future<void> delete(String id);

  /// Annotations whose range touches [chapter] (start.chapter <= chapter <= end.chapter), by start.
  Stream<List<Annotation>> watchChapter(String bookId, int chapter);

  /// Every annotation of the book, by start, then createdAt.
  Stream<List<Annotation>> watchBook(String bookId);

  /// Every live annotation of every book, newest `updatedAt` first (ties: newest `createdAt`).
  Stream<List<Annotation>> watchAll();

  /// The book id of every add, update and delete (for auto-sync).
  Stream<String> get changes;
}

/// Saved words (docs/modules/dictionary.md, "data additions"). Deletes are tombstones.
abstract interface class VocabRepo {
  /// Adds a card (UUIDv7, createdAt now). The same lemma saved again at the same anchor (or, without an anchor, the
  /// same sentence in the same book) returns the existing card instead of a duplicate.
  Future<VocabCard> add({
    required String word,
    required String lemma,
    String? bookId,
    TextRange? range,
    String? sentence,
    VocabSnapshot? snapshot,
  });

  /// Tombstones the card; nothing happens for an unknown id.
  Future<void> delete(String id);

  /// Every card, newest first.
  Stream<List<VocabCard>> watchAll();

  /// The cards saved from one book, newest first.
  Stream<List<VocabCard>> watchBook(String bookId);

  /// One word's cards (by lemma, lower-case), oldest first: the content of its note file.
  Stream<List<VocabCard>> watchLemma(String lemma);

  /// Lower-case lemmas and surface forms of every live card: the underline set. Emits when it changes.
  Stream<Set<String>> watchSavedForms();

  /// The lemma of every card added or deleted (for auto-sync).
  Stream<String> get changes;
}

/// Reading sessions (docs/modules/stats.md, "data additions"). Rows are written by one device and only grow while
/// open, so saving merges with [mergeSessions].
abstract interface class SessionsRepo {
  /// Upserts by id and never replaces a row by a smaller one. [emitOp] false is a local checkpoint (no op).
  Future<void> save(ReadingSession s, {bool emitOp = true});

  /// Every live session of every device, newest `startedAt` first.
  Stream<List<ReadingSession>> watchAll();

  /// The live sessions of one book, newest first.
  Stream<List<ReadingSession>> watchBook(String bookId);
}

/// Device-local chapter lengths of books (derived from the file; never synced).
abstract interface class ChapterLengthsRepo {
  Future<({ChapterLengths lengths, bool complete})?> get(String bookId);

  /// Emits the table once it is complete, null before.
  Stream<ChapterLengths?> watchComplete(String bookId);

  /// Saves the table; a complete one also sets `books.charCount` (no op: every device derives the same number).
  Future<void> save(
    String bookId,
    ChapterLengths lengths, {
    required bool complete,
  });
}

/// Receives every write to a synced table. Phase 8 wires the op log.
abstract interface class OpSink {
  Future<void> append(String table, String rowId, Map<String, Object?> row);
}

/// The sink used until Phase 8.
final class NoOpSink implements OpSink {
  const NoOpSink();

  @override
  Future<void> append(String table, String rowId, Map<String, Object?> row) =>
      Future.value();
}

/// Settings keys used by the reader.
abstract final class SettingsKeys {
  /// The notes folder, where every Markdown export goes (`Books/`, `Vocabulary/`): a folder path (desktop) or a SAF
  /// tree URI (Android).
  static const notesFolder = 'notes.folder';

  /// `'true'` when the notes folder is kept in sync with every change.
  static const notesAutoSync = 'notes.autoSync';

  /// `'2'` once the flat Phase 5 exports in the notes folder have been moved into `Books/`.
  static const notesLayoutVersion = 'notes.layoutVersion';

  /// Phase 5's name of [notesFolder]. Read once as a fallback and copied; never written after Phase 6.
  static const annotationsExportFolder = 'annotations.exportFolder';

  /// Phase 5's name of [notesAutoSync] (same rule).
  static const annotationsAutoSync = 'annotations.autoSync';

  /// The last used [ReaderPrefs], given to books not opened yet.
  static const readerDefaults = 'reader.defaults';

  /// The [ReaderPrefs] of one book.
  static String readerBook(String bookId) => 'reader.book.$bookId';
}
