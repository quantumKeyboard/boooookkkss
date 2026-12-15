import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:meta/meta.dart';
import 'package:uuid/uuid.dart';

import 'annotations_impl.dart';
import 'library_impl.dart';
import 'repos.dart';
import 'repos_impl.dart';
import 'tables.dart';
import 'vocab_impl.dart';

part 'database.g.dart';

/// The drift database (schema version 2 = DESIGN §11 + watched roots). Package-private: callers use [AppDatabase].
@DriftDatabase(
  tables: [
    Books,
    BookFiles,
    WatchedRoots,
    Shelves,
    Collections,
    CollectionBooks,
    Tags,
    BookTags,
    Progress,
    Annotations,
    Sessions,
    Vocab,
    Recaps,
    ChunkSummaries,
    LayoutCache,
    Settings,
    SyncState,
  ],
)
final class BkDatabase extends _$BkDatabase {
  BkDatabase(super.e);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(watchedRoots);
        await m.addColumn(bookFiles, bookFiles.rootId);
        await m.addColumn(bookFiles, bookFiles.mtimeMs);
      }
      if (from < 3) {
        await m.addColumn(vocab, vocab.lemma);
        await m.addColumn(vocab, vocab.chapter);
        await m.addColumn(vocab, vocab.startOffset);
        await m.addColumn(vocab, vocab.endOffset);
        await m.addColumn(vocab, vocab.prefix);
        await m.addColumn(vocab, vocab.suffix);
        await customStatement(
          'UPDATE vocab SET lemma = lower(word) WHERE lemma IS NULL',
        );
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await deviceId(); // made on first open
    },
  );

  String? _deviceId;

  /// This device's id (a UUIDv4 in `sync_state`, made on first open).
  Future<String> deviceId() async {
    final cached = _deviceId;
    if (cached != null) return cached;
    final row = await select(syncState).getSingleOrNull();
    if (row != null) return _deviceId = row.deviceId;
    final id = const Uuid().v4();
    await into(syncState).insert(SyncStateCompanion.insert(deviceId: id));
    return _deviceId = id;
  }
}

/// The app's database: the DESIGN §11 schema and the repositories over it. Queries run on drift's
/// background isolate, never on the caller's.
final class AppDatabase {
  AppDatabase._(this._db, OpSink opSink)
    : books = DriftBooksRepo(_db, opSink),
      progress = DriftProgressRepo(_db, opSink),
      settings = DriftSettingsRepo(_db, opSink),
      layoutCache = DriftLayoutCacheRepo(_db),
      library = DriftLibraryRepo(_db, opSink),
      collections = DriftCollectionsRepo(_db, opSink),
      tags = DriftTagsRepo(_db, opSink),
      annotations = DriftAnnotationsRepo(_db, opSink),
      vocab = DriftVocabRepo(_db, opSink);

  final BkDatabase _db;

  final BooksRepo books;
  final ProgressRepo progress;
  final SettingsRepo settings;
  final LibraryRepo library;
  final CollectionsRepo collections;
  final TagsRepo tags;
  final AnnotationsRepo annotations;
  final VocabRepo vocab;

  /// Device-local, never synced.
  final LayoutCacheRepo layoutCache;

  /// Opens (or creates) the database file at [filePath].
  static Future<AppDatabase> open(
    String filePath, {
    OpSink opSink = const NoOpSink(),
  }) async {
    final db = BkDatabase(NativeDatabase.createInBackground(File(filePath)));
    await db.deviceId(); // opens it: schema errors surface here, not later
    return AppDatabase._(db, opSink);
  }

  /// A fresh in-memory database (tests).
  static AppDatabase inMemory({OpSink opSink = const NoOpSink()}) =>
      AppDatabase._(BkDatabase(NativeDatabase.memory()), opSink);

  Future<void> close() async {
    await (annotations as DriftAnnotationsRepo).dispose();
    await (vocab as DriftVocabRepo).dispose();
    await _db.close();
  }
}

/// The drift database behind [db], for tests in this package.
@visibleForTesting
BkDatabase debugDatabaseOf(AppDatabase db) => db._db;
