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

  /// Opened books, most recently opened first.
  Stream<List<Book>> watchRecent({int limit = 12});
}

/// One reading position per book.
abstract interface class ProgressRepo {
  Future<BookProgress?> get(String bookId);
  Stream<BookProgress?> watch(String bookId);
  Future<void> save(BookProgress progress);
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
  /// The last used [ReaderPrefs], given to books not opened yet.
  static const readerDefaults = 'reader.defaults';

  /// The [ReaderPrefs] of one book.
  static String readerBook(String bookId) => 'reader.book.$bookId';
}
