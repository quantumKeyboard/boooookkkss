# Module: data

**Status:** FINAL for Phase 3 (repos of later phases are added in their phases) · **Path:** `packages/data/` ·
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

## Rules
- Schema = DESIGN §11, every table, version 1. Synced tables carry `id`, `hlc`, `deleted`, `deviceId`. Until Phase 8
  `hlc` is `''` and `deviceId` is the device id stored in `sync_state` (a UUIDv4 made on first open).
- Settings keys used in Phase 3: `reader.defaults` (ReaderPrefs JSON, the last used prefs) and
  `reader.book.<bookId>` (ReaderPrefs JSON of that book).
- `layout_cache` blob = `ChapterPages.encode()`; the PK is (bookId, signature, chapter).

## Tests
In-memory drift: each repo's behaviour and its streams; `ensureOpened` is idempotent by hash; schema verification
(`drift_dev schema dump` + generated `schema_v1` test) so later migrations are checked.
