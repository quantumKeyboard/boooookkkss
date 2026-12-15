import 'dart:async';

import 'package:domain/domain.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'repos.dart';

DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

/// `updatedAt` lives in `hlc` as a millisecond string until Phase 8 (docs/modules/annotations.md).
int _updatedMs(AnnotationRow r) => int.tryParse(r.hlc) ?? r.createdAt;

Annotation _annotation(AnnotationRow r) {
  Anchor at(int chapter, int offset) =>
      Anchor(bookId: r.bookId, chapter: chapter, offset: offset);
  return Annotation(
    id: r.id,
    bookId: r.bookId,
    kind: AnnotationKind.values.firstWhere(
      (k) => k.name == r.kind,
      orElse: () => AnnotationKind.highlight,
    ),
    range: TextRange(
      start: at(r.chapter, r.startOffset),
      end: at(r.endChapter, r.endOffset),
      quote: r.quote,
      prefix: r.prefix,
      suffix: r.suffix,
    ),
    color: HighlightColor.values.firstWhere(
      (c) => c.name == r.color,
      orElse: () => HighlightColor.yellow,
    ),
    note: r.note,
    createdAt: _utc(r.createdAt),
    updatedAt: _utc(_updatedMs(r)),
  );
}

Map<String, Object?> _op(Annotation a) => {
  'id': a.id,
  'bookId': a.bookId,
  'kind': a.kind.name,
  'chapter': a.range.start.chapter,
  'startOffset': a.range.start.offset,
  'endChapter': a.range.end.chapter,
  'endOffset': a.range.end.offset,
  'quote': a.range.quote,
  'prefix': a.range.prefix,
  'suffix': a.range.suffix,
  'note': a.note,
  'color': a.color.name,
  'createdAt': a.createdAt.millisecondsSinceEpoch,
  'updatedAt': a.updatedAt.millisecondsSinceEpoch,
};

final class DriftAnnotationsRepo implements AnnotationsRepo {
  DriftAnnotationsRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;
  final _changes = StreamController<String>.broadcast();

  Future<void> dispose() => _changes.close();

  /// Strictly increasing per repo, so an update right after a write still moves updatedAt forward.
  var _lastMs = 0;
  int _now() {
    final ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    _lastMs = ms > _lastMs ? ms : _lastMs + 1;
    return _lastMs;
  }

  void _changed(String bookId) {
    if (!_changes.isClosed) _changes.add(bookId);
  }

  @override
  Stream<String> get changes => _changes.stream;

  @override
  Future<Annotation> add({
    required String bookId,
    required AnnotationKind kind,
    required TextRange range,
    HighlightColor color = HighlightColor.yellow,
    String? note,
  }) async {
    final id = const Uuid().v7();
    final now = _now();
    await _db
        .into(_db.annotations)
        .insert(
          AnnotationsCompanion.insert(
            id: id,
            hlc: Value('$now'),
            deviceId: await _db.deviceId(),
            bookId: bookId,
            kind: kind.name,
            chapter: range.start.chapter,
            startOffset: range.start.offset,
            endChapter: range.end.chapter,
            endOffset: range.end.offset,
            quote: Value(range.quote),
            prefix: Value(range.prefix),
            suffix: Value(range.suffix),
            note: Value(note),
            color: Value(color.name),
            createdAt: now,
          ),
        );
    final a = Annotation(
      id: id,
      bookId: bookId,
      kind: kind,
      range: range,
      color: color,
      note: note,
      createdAt: _utc(now),
      updatedAt: _utc(now),
    );
    await _sink.append('annotations', id, _op(a));
    _changed(bookId);
    return a;
  }

  @override
  Future<void> update(Annotation a) async {
    final now = _now();
    final r = a.range;
    await (_db.update(_db.annotations)..where((t) => t.id.equals(a.id))).write(
      AnnotationsCompanion(
        hlc: Value('$now'),
        kind: Value(a.kind.name),
        chapter: Value(r.start.chapter),
        startOffset: Value(r.start.offset),
        endChapter: Value(r.end.chapter),
        endOffset: Value(r.end.offset),
        quote: Value(r.quote),
        prefix: Value(r.prefix),
        suffix: Value(r.suffix),
        note: Value(a.note),
        color: Value(a.color.name),
      ),
    );
    await _sink.append(
      'annotations',
      a.id,
      _op(a.copyWith(updatedAt: _utc(now))),
    );
    _changed(a.bookId);
  }

  @override
  Future<void> delete(String id) async {
    final row = await (_db.select(
      _db.annotations,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return;
    await (_db.update(_db.annotations)..where((t) => t.id.equals(id))).write(
      AnnotationsCompanion(deleted: const Value(true), hlc: Value('${_now()}')),
    );
    await _sink.append('annotations', id, {'id': id, 'deleted': true});
    _changed(row.bookId);
  }

  List<OrderingTerm Function($AnnotationsTable)> get _order => [
    (t) => OrderingTerm.asc(t.chapter),
    (t) => OrderingTerm.asc(t.startOffset),
    (t) => OrderingTerm.asc(t.createdAt),
  ];

  @override
  Stream<List<Annotation>> watchChapter(String bookId, int chapter) =>
      (_db.select(_db.annotations)
            ..where(
              (t) =>
                  t.bookId.equals(bookId) &
                  t.deleted.equals(false) &
                  t.chapter.isSmallerOrEqualValue(chapter) &
                  t.endChapter.isBiggerOrEqualValue(chapter),
            )
            ..orderBy(_order))
          .watch()
          .map((rows) => rows.map(_annotation).toList());

  @override
  Stream<List<Annotation>> watchBook(String bookId) =>
      (_db.select(_db.annotations)
            ..where((t) => t.bookId.equals(bookId) & t.deleted.equals(false))
            ..orderBy(_order))
          .watch()
          .map((rows) => rows.map(_annotation).toList());

  @override
  Stream<List<Annotation>> watchAll() =>
      (_db.select(
        _db.annotations,
      )..where((t) => t.deleted.equals(false))).watch().map((rows) {
        // `updatedAt` is stored as a string (`hlc`), so the order is made here, as numbers.
        final all = rows.map(_annotation).toList();
        all.sort((a, b) {
          final byUpdated = b.updatedAt.compareTo(a.updatedAt);
          return byUpdated != 0
              ? byUpdated
              : b.createdAt.compareTo(a.createdAt);
        });
        return all;
      });
}
