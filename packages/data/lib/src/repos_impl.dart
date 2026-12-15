import 'package:domain/domain.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'library_impl.dart' show bookFromRow;
import 'repos.dart';

int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

Book _book(BookRow r) => bookFromRow(r);

final class DriftBooksRepo implements BooksRepo {
  DriftBooksRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  AnnotationsRepo? _annotations;
  SessionsRepo? _sessions;

  /// The repositories [remove] uses for `alsoNotes` (set once by [AppDatabase]).
  void attach({
    required AnnotationsRepo annotations,
    required SessionsRepo sessions,
  }) {
    _annotations = annotations;
    _sessions = sessions;
  }

  @override
  Future<void> remove(String bookId, {bool alsoNotes = false}) async {
    final linkOps = <(String, String)>[];
    final row = await _db.transaction(() async {
      final book = await (_db.select(
        _db.books,
      )..where((b) => b.id.equals(bookId))).getSingleOrNull();
      if (book == null) return null;
      await (_db.update(_db.books)..where((b) => b.id.equals(bookId))).write(
        const BooksCompanion(deleted: Value(true)),
      );
      final collections = await (_db.select(
        _db.collectionBooks,
      )..where((c) => c.bookId.equals(bookId) & c.deleted.equals(false))).get();
      await (_db.update(_db.collectionBooks)
            ..where((c) => c.bookId.equals(bookId)))
          .write(const CollectionBooksCompanion(deleted: Value(true)));
      for (final c in collections) {
        linkOps.add(('collection_books', c.id));
      }
      final tags = await (_db.select(
        _db.bookTags,
      )..where((t) => t.bookId.equals(bookId) & t.deleted.equals(false))).get();
      await (_db.update(_db.bookTags)..where((t) => t.bookId.equals(bookId)))
          .write(const BookTagsCompanion(deleted: Value(true)));
      for (final t in tags) {
        linkOps.add(('book_tags', t.id));
      }
      // Derived and device-local: regenerated if the book is ever opened again.
      await (_db.delete(
        _db.layoutCache,
      )..where((l) => l.bookId.equals(bookId))).go();
      await (_db.delete(
        _db.bookChapterLengths,
      )..where((l) => l.bookId.equals(bookId))).go();
      return (_db.select(
        _db.books,
      )..where((b) => b.id.equals(bookId))).getSingle();
    });
    if (row == null) return;
    await _sink.append('books', row.id, row.toJson());
    for (final (table, id) in linkOps) {
      await _sink.append(table, id, {'id': id, 'deleted': true});
    }
    if (alsoNotes) {
      final annotations = _annotations, sessions = _sessions;
      if (annotations != null) {
        for (final a in await annotations.watchBook(bookId).first) {
          await annotations.delete(a.id);
        }
      }
      if (sessions != null) {
        for (final s in await sessions.watchBook(bookId).first) {
          await sessions.save(s.copyWith(deleted: true));
        }
      }
    }
  }

  @override
  Future<Book> ensureOpened({
    required String partialHash,
    required BookFormat format,
    required String localPath,
    required int sizeBytes,
    String? title,
    String? author,
  }) async {
    final now = _nowMs();
    final deviceId = await _db.deviceId();
    final row = await _db.transaction(() async {
      final existing = await (_db.select(
        _db.books,
      )..where((b) => b.partialHash.equals(partialHash))).getSingleOrNull();
      final String id;
      if (existing == null) {
        id = const Uuid().v7();
        await _db
            .into(_db.books)
            .insert(
              BooksCompanion.insert(
                id: id,
                deviceId: deviceId,
                partialHash: partialHash,
                format: format.name,
                title: Value(title),
                author: Value(author),
                addedAt: now,
                lastOpenedAt: Value(now),
              ),
            );
      } else {
        id = existing.id;
        await (_db.update(_db.books)..where((b) => b.id.equals(id))).write(
          BooksCompanion(
            lastOpenedAt: Value(now),
            deleted: const Value(false),
            title: title == null ? const Value.absent() : Value(title),
            author: author == null ? const Value.absent() : Value(author),
          ),
        );
      }
      // A file the indexer found in a watched root stays where the root has it: opening the same book from
      // somewhere else (a picked copy) must not move it out of its shelf.
      final file = await (_db.select(
        _db.bookFiles,
      )..where((f) => f.bookId.equals(id))).getSingleOrNull();
      if (file == null || file.rootId == null || file.presence != 'local') {
        await _db
            .into(_db.bookFiles)
            .insertOnConflictUpdate(
              BookFilesCompanion.insert(
                bookId: id,
                localPath: localPath,
                presence: 'local',
                sizeBytes: sizeBytes,
              ),
            );
      }
      return (_db.select(_db.books)..where((b) => b.id.equals(id))).getSingle();
    });
    await _sink.append('books', row.id, row.toJson());
    return _book(row);
  }

  @override
  Future<Book?> byId(String id) async {
    final row = await (_db.select(
      _db.books,
    )..where((b) => b.id.equals(id))).getSingleOrNull();
    return row == null ? null : _book(row);
  }

  @override
  Future<String?> localPath(String bookId) async {
    final row = await (_db.select(
      _db.bookFiles,
    )..where((f) => f.bookId.equals(bookId))).getSingleOrNull();
    return row?.localPath;
  }

  @override
  Stream<Map<String, String>> watchTitles() => _db
      .select(_db.books)
      .watch()
      .map(
        (rows) => {
          for (final r in rows)
            if (r.title != null) r.id: r.title!,
        },
      );

  @override
  Stream<List<Book>> watchRecent({int limit = 12}) {
    final q = _db.select(_db.books)
      ..where((b) => b.lastOpenedAt.isNotNull() & b.deleted.equals(false))
      ..orderBy([(b) => OrderingTerm.desc(b.lastOpenedAt)])
      ..limit(limit);
    return q.watch().map((rows) => [for (final r in rows) _book(r)]);
  }
}

final class DriftProgressRepo implements ProgressRepo {
  DriftProgressRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  BookProgress _progress(ProgressRow r) => BookProgress(
    anchor: Anchor(bookId: r.bookId, chapter: r.chapter, offset: r.offset),
    percent: r.percent,
    updatedAt: _utc(r.updatedAt),
  );

  SimpleSelectStatement<$ProgressTable, ProgressRow> _byBook(String bookId) =>
      _db.select(_db.progress)..where((p) => p.bookId.equals(bookId));

  @override
  Future<BookProgress?> get(String bookId) async {
    final row = await _byBook(bookId).getSingleOrNull();
    return row == null ? null : _progress(row);
  }

  @override
  Stream<BookProgress?> watch(String bookId) =>
      _byBook(bookId)
          .watchSingleOrNull()
          .map((r) => r == null ? null : _progress(r));

  @override
  Stream<List<double>> watchAllPercents() => _db
      .select(_db.progress)
      .watch()
      .map((rows) => [for (final r in rows) r.percent]);

  @override
  Future<void> save(BookProgress progress) async {
    final a = progress.anchor;
    final row = ProgressCompanion.insert(
      bookId: a.bookId,
      chapter: a.chapter,
      offset: a.offset,
      percent: progress.percent,
      updatedAt: progress.updatedAt.toUtc().millisecondsSinceEpoch,
      deviceId: await _db.deviceId(),
    );
    await _db.into(_db.progress).insertOnConflictUpdate(row);
    await _sink.append('progress', a.bookId, {
      'bookId': a.bookId,
      'chapter': a.chapter,
      'offset': a.offset,
      'percent': progress.percent,
    });
  }
}

final class DriftSettingsRepo implements SettingsRepo {
  DriftSettingsRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  SimpleSelectStatement<$SettingsTable, SettingRow> _byKey(String key) =>
      _db.select(_db.settings)..where((s) => s.key.equals(key));

  @override
  Future<String?> get(String key) async =>
      (await _byKey(key).getSingleOrNull())?.value;

  @override
  Stream<String?> watch(String key) =>
      _byKey(key).watchSingleOrNull().map((r) => r?.value);

  @override
  Future<void> put(String key, String value) async {
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: key,
            value: value,
            deviceId: await _db.deviceId(),
          ),
        );
    await _sink.append('settings', key, {'key': key, 'value': value});
  }
}

/// Device-local: never sent to the op sink.
final class DriftLayoutCacheRepo implements LayoutCacheRepo {
  DriftLayoutCacheRepo(this._db);

  final BkDatabase _db;

  @override
  Future<ChapterPages?> get({
    required String bookId,
    required String signature,
    required int chapter,
  }) async {
    final row =
        await (_db.select(_db.layoutCache)..where(
              (c) =>
                  c.bookId.equals(bookId) &
                  c.signature.equals(signature) &
                  c.chapter.equals(chapter),
            ))
            .getSingleOrNull();
    return row == null ? null : ChapterPages.decode(row.pageOffsetsBlob);
  }

  @override
  Future<void> put({
    required String bookId,
    required String signature,
    required ChapterPages pages,
  }) => _db
      .into(_db.layoutCache)
      .insertOnConflictUpdate(
        LayoutCacheCompanion.insert(
          bookId: bookId,
          signature: signature,
          chapter: pages.chapter,
          pageOffsetsBlob: pages.encode(),
          writtenAt: _nowMs(),
        ),
      );

  @override
  Future<void> prune({required String bookId, int keep = 3}) =>
      _db.customStatement(
        'DELETE FROM layout_cache WHERE book_id = ?1 AND signature NOT IN ('
        'SELECT signature FROM layout_cache WHERE book_id = ?1 '
        'GROUP BY signature ORDER BY MAX(written_at) DESC LIMIT ?2)',
        [bookId, keep],
      );
}
