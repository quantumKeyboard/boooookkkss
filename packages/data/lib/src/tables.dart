// The schema of DESIGN §11, version 1. Timestamps are milliseconds since the epoch (UTC) in integer columns.
//
// Synced tables carry `hlc` ('' until Phase 8), `deleted` (tombstone) and `deviceId`. Device-local tables
// (book_files, shelves, chunk_summaries, layout_cache, sync_state) carry none of them.
import 'package:drift/drift.dart';

/// Columns every synced table has (DESIGN §11).
mixin Synced on Table {
  TextColumn get hlc => text().withDefault(const Constant(''))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  TextColumn get deviceId => text()();
}

/// Synced tables keyed by a UUIDv7 `id`.
mixin SyncedRecord on Table {
  TextColumn get id => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('BookRow')
class Books extends Table with Synced, SyncedRecord {
  TextColumn get partialHash => text().unique()();
  TextColumn get format => text()();
  TextColumn get title => text().nullable()();
  TextColumn get author => text().nullable()();
  TextColumn get coverPath => text().nullable()();
  IntColumn get dominantColor => integer().nullable()();
  TextColumn get shelfPath => text().nullable()();
  IntColumn get addedAt => integer()();
  IntColumn get lastOpenedAt => integer().nullable()();
  IntColumn get charCount => integer().nullable()();
  BoolColumn get hasTextLayer => boolean().withDefault(const Constant(true))();
}

/// Device-local: where this device keeps a book's file.
@DataClassName('BookFileRow')
class BookFiles extends Table {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get localPath => text()();

  /// local | cloud | downloading
  TextColumn get presence => text()();
  IntColumn get sizeBytes => integer()();

  /// Schema v2: the watched root the file came from (null for picker-opened books) and its modified time.
  TextColumn get rootId => text().nullable()();
  IntColumn get mtimeMs => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {bookId};
}

/// Device-local (schema v2): the folders the user added to the library.
@DataClassName('WatchedRootRow')
class WatchedRoots extends Table {
  TextColumn get id => text()();

  /// folder | saf
  TextColumn get kind => text()();
  TextColumn get path => text()();
  TextColumn get uri => text().nullable()();
  TextColumn get displayName => text()();
  IntColumn get addedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  String get tableName => 'watched_roots';
}

/// Device-local, derived from the watched folders.
@DataClassName('ShelfRow')
class Shelves extends Table {
  TextColumn get id => text()();
  TextColumn get folderPath => text()();
  TextColumn get displayName => text()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CollectionRow')
class Collections extends Table with Synced, SyncedRecord {
  TextColumn get name => text()();
}

@DataClassName('CollectionBookRow')
class CollectionBooks extends Table with Synced, SyncedRecord {
  TextColumn get collectionId => text().references(Collections, #id)();
  TextColumn get bookId => text().references(Books, #id)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {collectionId, bookId},
  ];
}

@DataClassName('TagRow')
class Tags extends Table with Synced, SyncedRecord {
  TextColumn get name => text()();
}

@DataClassName('BookTagRow')
class BookTags extends Table with Synced, SyncedRecord {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {bookId, tagId},
  ];
}

/// One row per book. DESIGN §11 plus `updatedAt` (the reader's "last read" time; the HLC orders merges).
@DataClassName('ProgressRow')
class Progress extends Table {
  TextColumn get bookId => text().references(Books, #id)();
  IntColumn get chapter => integer()();
  IntColumn get offset => integer()();
  RealColumn get percent => real()();
  IntColumn get updatedAt => integer()();
  TextColumn get updatedHlc => text().withDefault(const Constant(''))();
  TextColumn get deviceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {bookId};

  @override
  String get tableName => 'progress';
}

@DataClassName('AnnotationRow')
@TableIndex(name: 'annotations_by_chapter', columns: {#bookId, #chapter})
class Annotations extends Table with Synced, SyncedRecord {
  TextColumn get bookId => text().references(Books, #id)();

  /// highlight | note | bookmark
  TextColumn get kind => text()();
  IntColumn get chapter => integer()();
  IntColumn get startOffset => integer()();
  IntColumn get endChapter => integer()();
  IntColumn get endOffset => integer()();
  TextColumn get quote => text().nullable()();
  TextColumn get prefix => text().nullable()();
  TextColumn get suffix => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get color => text().nullable()();
  IntColumn get createdAt => integer()();
}

@DataClassName('SessionRow')
class Sessions extends Table with Synced, SyncedRecord {
  TextColumn get bookId => text().references(Books, #id)();
  IntColumn get startedAt => integer()();
  IntColumn get endedAt => integer()();
  IntColumn get activeSeconds => integer()();
  IntColumn get charsRead => integer()();
}

@DataClassName('VocabRow')
class Vocab extends Table with Synced, SyncedRecord {
  TextColumn get word => text()();
  TextColumn get bookId => text().nullable().references(Books, #id)();
  TextColumn get sentence => text().nullable()();
  TextColumn get definitionSnapshot => text().nullable()();
  IntColumn get createdAt => integer()();

  /// Schema v3: the lemma ("run" for "Running") and the word's anchored range in its chapter, with context for
  /// re-anchoring (docs/modules/dictionary.md).
  TextColumn get lemma => text().nullable()();
  IntColumn get chapter => integer().nullable()();
  IntColumn get startOffset => integer().nullable()();
  IntColumn get endOffset => integer().nullable()();
  TextColumn get prefix => text().nullable()();
  TextColumn get suffix => text().nullable()();

  @override
  String get tableName => 'vocab';
}

@DataClassName('RecapRow')
class Recaps extends Table {
  TextColumn get bookId => text().references(Books, #id)();
  IntColumn get uptoChapter => integer()();
  IntColumn get uptoOffset => integer()();
  TextColumn get whereYouLeftOff => text()();
  TextColumn get storySoFar => text()();
  TextColumn get style => text()();
  TextColumn get modelId => text()();
  TextColumn get updatedHlc => text().withDefault(const Constant(''))();
  TextColumn get deviceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {bookId};
}

/// Device-local cache.
@DataClassName('ChunkSummaryRow')
class ChunkSummaries extends Table {
  TextColumn get bookHash => text()();
  IntColumn get chunkStart => integer()();
  IntColumn get chunkEnd => integer()();
  TextColumn get modelId => text()();
  TextColumn get summary => text()();

  @override
  Set<Column<Object>> get primaryKey => {
    bookHash,
    chunkStart,
    chunkEnd,
    modelId,
  };
}

/// Device-local, never synced: page-offset tables by layout signature. `writtenAt` orders pruning.
@DataClassName('LayoutCacheRow')
class LayoutCache extends Table {
  TextColumn get bookId => text().references(Books, #id)();
  TextColumn get signature => text()();
  IntColumn get chapter => integer()();
  BlobColumn get pageOffsetsBlob => blob()();
  IntColumn get writtenAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {bookId, signature, chapter};

  @override
  String get tableName => 'layout_cache';
}

/// Device-local, never synced (schema v4): characters of chapter text per chapter, derived from the book file.
/// A scan may be saved partial (`complete` false) and resumed (docs/modules/stats.md).
@DataClassName('ChapterLengthsRow')
class BookChapterLengths extends Table {
  TextColumn get bookId => text().references(Books, #id)();
  IntColumn get chapterCount => integer()();
  BlobColumn get lengths => blob()();
  BoolColumn get complete => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {bookId};

  @override
  String get tableName => 'book_chapter_lengths';
}

@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  TextColumn get hlc => text().withDefault(const Constant(''))();
  TextColumn get deviceId => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Device-local: this device's id (the one row) and sync cursors.
@DataClassName('SyncStateRow')
class SyncState extends Table {
  TextColumn get deviceId => text()();
  IntColumn get lastSeq => integer().withDefault(const Constant(0))();
  TextColumn get peerCursors => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {deviceId};

  @override
  String get tableName => 'sync_state';
}
