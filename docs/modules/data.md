# Module: data

**Status:** FINAL for Phases 3–7 (repos of later phases are added in their phases) · **Path:** `packages/data/` ·
**Depends on:** domain, drift (SQLite comes from `sqlite3` 3.x build hooks, so the package stays pure Dart; no
`drift_flutter`), `uuid`

## Responsibility
The drift (SQLite) database with the whole schema of DESIGN §11 (schema version 1), and repositories that expose
domain types and streams. No Flutter widgets. Every query runs on drift's background isolate
(`NativeDatabase.createInBackground`), never on the UI isolate.

## Public API (contract)
```dart
final class AppDatabase {
  static Future<AppDatabase> open(String filePath, {OpSink opSink = const NoOpSink()});
  static AppDatabase inMemory({OpSink opSink = const NoOpSink()});   // tests
  BooksRepo get books;
  ProgressRepo get progress;
  SettingsRepo get settings;
  LayoutCacheRepo get layoutCache;
  Future<void> close();
}

abstract interface class BooksRepo {
  /// Upsert by partialHash: a new book gets a UUIDv7 id. Sets lastOpenedAt = now and the device-local
  /// book_files row (localPath, presence local, sizeBytes). Title/author are filled only when non-null.
  Future<Book> ensureOpened({required String partialHash, required BookFormat format, required String localPath,
                             required int sizeBytes, String? title, String? author});
  Future<Book?> byId(String id);
  Future<String?> localPath(String bookId);
  Stream<List<Book>> watchRecent({int limit = 12});   // lastOpenedAt desc, opened books only
}

abstract interface class ProgressRepo {
  Future<BookProgress?> get(String bookId);
  Stream<BookProgress?> watch(String bookId);
  Future<void> save(BookProgress progress);           // one row per book (upsert)
}

abstract interface class SettingsRepo {             // key → string (JSON where structured)
  Future<String?> get(String key);
  Stream<String?> watch(String key);
  Future<void> put(String key, String value);
}

abstract interface class LayoutCacheRepo {          // device-local, never synced
  Future<ChapterPages?> get({required String bookId, required String signature, required int chapter});
  Future<void> put({required String bookId, required String signature, required ChapterPages pages});
  /// Keeps the [keep] most recently written signatures of the book, deletes the rest.
  Future<void> prune({required String bookId, int keep = 3});
}

/// Phase 8 wires the op log; until then writes call a no-op sink.
abstract interface class OpSink { Future<void> append(String table, String rowId, Map<String, Object?> row); }
final class NoOpSink implements OpSink { const NoOpSink(); ... }
```

## Phase 4 additions (FINAL): schema version 2
Migration v1 → v2 (a drift step, `schema_v2` test generated):
- new device-local table `watched_roots(id TEXT PK, kind TEXT, path TEXT, uri TEXT NULL, displayName TEXT, addedAt INT)`;
- `book_files` gains `rootId TEXT NULL` (which root the file came from; null for picker-opened books) and
  `mtimeMs INT NULL`;
- the `shelves` table stays empty: shelves are derived by query (`watchShelves`), so they cannot go stale.
```dart
// AppDatabase gains:  LibraryRepo get library;  CollectionsRepo get collections;  TagsRepo get tags;

abstract interface class LibraryRepo {
  // roots (device-local)
  Future<WatchedRoot> addRoot({required RootKind kind, required String path, String? uri, required String displayName});
  Future<void> removeRoot(String rootId);             // marks the root's files presence=cloud; deletes no book row
  Stream<List<WatchedRoot>> watchRoots();
  Future<List<WatchedRoot>> roots();

  // indexing
  /// Every book_files row of the root, for the diff: (bookId, partialHash, localPath, sizeBytes, mtimeMs, presence, hasCover).
  Future<List<IndexedFile>> filesOfRoot(String rootId);
  /// The file row of the book with this hash from any root (duplicate detection); null when none.
  Future<IndexedFile?> fileByHash(String partialHash);
  /// Upsert by partialHash (new → UUIDv7 id, addedAt now). Updates shelfPath, cover, colour, metadata and the
  /// device-local file row (localPath, size, mtime, rootId, presence local). A non-null title/author overwrites only
  /// when the stored one is null (the owner may edit titles later). Returns the book (existing id on a move).
  Future<Book> upsertIndexed(IndexedBook b);
  Future<void> markGone(Iterable<String> bookIds);    // presence = cloud
  Future<void> touchFile({required String bookId, required String localPath, required String? shelfPath,
                          required int sizeBytes, required int mtimeMs, required String rootId});   // a move: no re-open

  // reading the library
  Stream<List<LibraryEntry>> watchEntries();          // every non-deleted book with progress, presence, tag/collection ids
  Stream<List<ShelfCount>> watchShelves();            // (ShelfKey, bookCount) of books whose file is present or not
}

abstract interface class CollectionsRepo {
  Future<Collection> create(String name);  Future<void> rename(String id, String name);  Future<void> delete(String id);
  Future<void> add(String collectionId, String bookId);  Future<void> remove(String collectionId, String bookId);
  Stream<List<Collection>> watchAll();                // by name
}
abstract interface class TagsRepo {
  Future<Tag> create(String name);                    // existing name (case-insensitive) → that tag
  Future<void> delete(String id);
  Future<void> attach(String tagId, String bookId);  Future<void> detach(String tagId, String bookId);
  Stream<List<Tag>> watchAll();
}
```
Deletes of collections, tags and their links are tombstones (`deleted = 1`), as DESIGN §9.3 requires; reads skip them.
`BooksRepo.ensureOpened` keeps its contract (picker-opened books); it now also sets `rootId = null` only when the book
has no file row yet, so opening a root's book by picker never detaches it.

## Phase 5 additions (FINAL): no schema change
`AppDatabase.annotations` (`AnnotationsRepo`) over the v1 `annotations` table; the contract is in
docs/modules/annotations.md ("data additions"). Settings keys `annotations.exportFolder`, `annotations.autoSync`.

## Phase 6 additions (FINAL): schema version 3
The `vocab` table gains nullable `lemma`, `chapter`, `startOffset`, `endOffset`, `prefix`, `suffix`; `AppDatabase.vocab` is a
`VocabRepo`; settings keys `notes.folder`, `notes.autoSync`, `notes.layoutVersion`. The contract is in docs/modules/dictionary.md
("data additions"), including `AnnotationsRepo.watchAll`.

## Phase 7 additions (FINAL): schema version 4
Device-local table `book_chapter_lengths`; `AppDatabase.sessions` (`SessionsRepo`) and `AppDatabase.chapterLengths`
(`ChapterLengthsRepo`). The contract is in docs/modules/stats.md ("data additions").

## Rules
- Schema = DESIGN §11, every table, version 1. Synced tables carry `id`, `hlc`, `deleted`, `deviceId`. Until Phase 8
  `hlc` is `''` and `deviceId` is the device id stored in `sync_state` (a UUIDv4 made on first open).
- Settings keys used in Phase 3: `reader.defaults` (ReaderPrefs JSON, the last used prefs) and
  `reader.book.<bookId>` (ReaderPrefs JSON of that book).
- `layout_cache` blob = `ChapterPages.encode()`; the PK is (bookId, signature, chapter).

## Removing a book (addendum, owner-approved after M7, ticket T727)
`BooksRepo.remove(bookId, {alsoNotes = false})` (additive) tombstones the `books` row, its `collection_books` and
`book_tags` links, and drops the device-local derived rows (`layout_cache`, `book_chapter_lengths`). The user's file is
never touched. Progress, `book_files`, annotations, vocabulary and sessions stay; with `alsoNotes` its annotations and
sessions are tombstoned too. A tombstoned book stays out of every list and the indexer must not revive it:
`LibraryRepo.upsertIndexed` returns the existing row unchanged and `touchFile` leaves `deleted` alone. Only
`BooksRepo.ensureOpened` (the owner opening the file again) clears the tombstone.

## History after a removal (addendum, owner-approved after M7, ticket T730)
Two additive streams so that removing a book from the library never rewrites history: `ProgressRepo.watchAllPercents()`
(the percent of every progress row, removed books included, feeds "Books finished") and `BooksRepo.watchTitles()`
(book id → title for every book that has one, removed books included, names the books on the Stats page).

## Tests
In-memory drift: each repo's behaviour and its streams; `ensureOpened` is idempotent by hash; schema verification
(`drift_dev schema dump` + generated `schema_v1` test) so later migrations are checked.
