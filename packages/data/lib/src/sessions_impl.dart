import 'package:domain/domain.dart';
import 'package:drift/drift.dart';

import 'database.dart';
import 'repos.dart';

DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

ReadingSession _session(SessionRow r) => ReadingSession(
  id: r.id,
  bookId: r.bookId,
  deviceId: r.deviceId,
  startedAt: _utc(r.startedAt),
  endedAt: _utc(r.endedAt),
  activeSeconds: r.activeSeconds,
  charsRead: r.charsRead,
  deleted: r.deleted,
);

Map<String, Object?> _op(ReadingSession s) => {
  'id': s.id,
  'bookId': s.bookId,
  'deviceId': s.deviceId,
  'startedAt': s.startedAt.millisecondsSinceEpoch,
  'endedAt': s.endedAt.millisecondsSinceEpoch,
  'activeSeconds': s.activeSeconds,
  'charsRead': s.charsRead,
  'deleted': s.deleted,
};

final class DriftSessionsRepo implements SessionsRepo {
  DriftSessionsRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  @override
  Future<void> save(ReadingSession s, {bool emitOp = true}) async {
    final old = await (_db.select(
      _db.sessions,
    )..where((t) => t.id.equals(s.id))).getSingleOrNull();
    final merged = old == null ? s : mergeSessions([_session(old)], [s]).single;
    if (old == null || merged != _session(old)) {
      final row = SessionsCompanion.insert(
        id: s.id,
        hlc: Value('${merged.endedAt.millisecondsSinceEpoch}'),
        deleted: Value(merged.deleted),
        deviceId: merged.deviceId,
        bookId: merged.bookId,
        startedAt: merged.startedAt.millisecondsSinceEpoch,
        endedAt: merged.endedAt.millisecondsSinceEpoch,
        activeSeconds: merged.activeSeconds,
        charsRead: merged.charsRead,
      );
      await _db.into(_db.sessions).insertOnConflictUpdate(row);
    }
    if (emitOp) await _sink.append('sessions', s.id, _op(merged));
  }

  Stream<List<ReadingSession>> _watch([String? bookId]) {
    final q = _db.select(_db.sessions)
      ..where(
        (t) =>
            t.deleted.equals(false) &
            (bookId == null ? const Constant(true) : t.bookId.equals(bookId)),
      )
      ..orderBy([
        (t) => OrderingTerm.desc(t.startedAt),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return q.watch().map((rows) => [for (final r in rows) _session(r)]);
  }

  @override
  Stream<List<ReadingSession>> watchAll() => _watch();

  @override
  Stream<List<ReadingSession>> watchBook(String bookId) => _watch(bookId);
}

final class DriftChapterLengthsRepo implements ChapterLengthsRepo {
  DriftChapterLengthsRepo(this._db);

  final BkDatabase _db;

  @override
  Future<({ChapterLengths lengths, bool complete})?> get(String bookId) async {
    final r = await (_db.select(
      _db.bookChapterLengths,
    )..where((t) => t.bookId.equals(bookId))).getSingleOrNull();
    if (r == null) return null;
    try {
      return (lengths: ChapterLengths.decode(r.lengths), complete: r.complete);
    } on FormatException {
      return null; // a corrupt blob is a table that was never written
    }
  }

  @override
  Stream<ChapterLengths?> watchComplete(String bookId) =>
      (_db.select(
        _db.bookChapterLengths,
      )..where((t) => t.bookId.equals(bookId))).watchSingleOrNull().map((r) {
        if (r == null || !r.complete) return null;
        try {
          return ChapterLengths.decode(r.lengths);
        } on FormatException {
          return null;
        }
      });

  @override
  Future<void> save(
    String bookId,
    ChapterLengths lengths, {
    required bool complete,
  }) => _db.transaction(() async {
    await _db
        .into(_db.bookChapterLengths)
        .insertOnConflictUpdate(
          BookChapterLengthsCompanion.insert(
            bookId: bookId,
            chapterCount: lengths.chapterCount,
            lengths: lengths.encode(),
            complete: Value(complete),
          ),
        );
    if (complete) {
      await (_db.update(_db.books)..where((b) => b.id.equals(bookId))).write(
        BooksCompanion(charCount: Value(lengths.total)),
      );
    }
  });
}
