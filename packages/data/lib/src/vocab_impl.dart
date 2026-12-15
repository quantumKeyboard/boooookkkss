import 'dart:async';

import 'package:domain/domain.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'repos.dart';

DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

VocabCard _card(VocabRow r) {
  final bookId = r.bookId;
  final chapter = r.chapter;
  final start = r.startOffset;
  final end = r.endOffset;
  TextRange? range;
  if (bookId != null && chapter != null && start != null && end != null) {
    range = TextRange(
      start: Anchor(bookId: bookId, chapter: chapter, offset: start),
      end: Anchor(bookId: bookId, chapter: chapter, offset: end),
      quote: r.word,
      prefix: r.prefix,
      suffix: r.suffix,
    );
  }
  return VocabCard(
    id: r.id,
    word: r.word,
    lemma: r.lemma ?? r.word.toLowerCase(),
    bookId: bookId,
    range: range,
    sentence: r.sentence,
    snapshot: VocabSnapshot.tryParse(r.definitionSnapshot),
    createdAt: _utc(r.createdAt),
  );
}

Map<String, Object?> _op(VocabCard c) => {
  'id': c.id,
  'word': c.word,
  'lemma': c.lemma,
  'bookId': c.bookId,
  'chapter': c.range?.start.chapter,
  'startOffset': c.range?.start.offset,
  'endOffset': c.range?.end.offset,
  'prefix': c.range?.prefix,
  'suffix': c.range?.suffix,
  'sentence': c.sentence,
  'definitionSnapshot': c.snapshot?.toJsonString(),
  'createdAt': c.createdAt.millisecondsSinceEpoch,
};

bool _sameSet(Set<String> a, Set<String> b) =>
    a.length == b.length && a.containsAll(b);

final class DriftVocabRepo implements VocabRepo {
  DriftVocabRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;
  final _changes = StreamController<String>.broadcast();

  Future<void> dispose() => _changes.close();

  /// Strictly increasing per repo, so cards saved in one millisecond keep their order.
  var _lastMs = 0;
  int _now() {
    final ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    _lastMs = ms > _lastMs ? ms : _lastMs + 1;
    return _lastMs;
  }

  void _changed(String lemma) {
    if (!_changes.isClosed) _changes.add(lemma);
  }

  @override
  Stream<String> get changes => _changes.stream;

  Future<VocabRow?> _existing({
    required String lemma,
    String? bookId,
    TextRange? range,
    String? sentence,
  }) {
    final q = _db.select(_db.vocab)
      ..where((t) {
        var e = t.deleted.equals(false) & t.lemma.equals(lemma);
        e = e & (bookId == null ? t.bookId.isNull() : t.bookId.equals(bookId));
        if (range != null) {
          return e &
              t.chapter.equals(range.start.chapter) &
              t.startOffset.equals(range.start.offset);
        }
        e = e & t.startOffset.isNull();
        return e &
            (sentence == null
                ? t.sentence.isNull()
                : t.sentence.equals(sentence));
      })
      ..limit(1);
    return q.getSingleOrNull();
  }

  @override
  Future<VocabCard> add({
    required String word,
    required String lemma,
    String? bookId,
    TextRange? range,
    String? sentence,
    VocabSnapshot? snapshot,
  }) async {
    final known = await _existing(
      lemma: lemma,
      bookId: bookId,
      range: range,
      sentence: sentence,
    );
    if (known != null) return _card(known);
    final id = const Uuid().v7();
    final now = _now();
    await _db
        .into(_db.vocab)
        .insert(
          VocabCompanion.insert(
            id: id,
            hlc: Value('$now'),
            deviceId: await _db.deviceId(),
            word: word,
            bookId: Value(bookId),
            sentence: Value(sentence),
            definitionSnapshot: Value(snapshot?.toJsonString()),
            createdAt: now,
            lemma: Value(lemma),
            chapter: Value(range?.start.chapter),
            startOffset: Value(range?.start.offset),
            endOffset: Value(range?.end.offset),
            prefix: Value(range?.prefix),
            suffix: Value(range?.suffix),
          ),
        );
    // The stored range's quote is the word itself (it has its own column), as _card reads it back.
    final stored = range == null
        ? null
        : TextRange(
            start: range.start,
            end: range.end,
            quote: word,
            prefix: range.prefix,
            suffix: range.suffix,
          );
    final card = VocabCard(
      id: id,
      word: word,
      lemma: lemma,
      bookId: bookId,
      range: stored,
      sentence: sentence,
      snapshot: snapshot,
      createdAt: _utc(now),
    );
    await _sink.append('vocab', id, _op(card));
    _changed(lemma);
    return card;
  }

  @override
  Future<void> delete(String id) async {
    final row =
        await (_db.select(_db.vocab)
              ..where((t) => t.id.equals(id) & t.deleted.equals(false)))
            .getSingleOrNull();
    if (row == null) return;
    await (_db.update(_db.vocab)..where((t) => t.id.equals(id))).write(
      VocabCompanion(deleted: const Value(true), hlc: Value('${_now()}')),
    );
    await _sink.append('vocab', id, {'id': id, 'deleted': true});
    _changed(row.lemma ?? row.word.toLowerCase());
  }

  Stream<List<VocabCard>> _watch(
    Expression<bool> Function($VocabTable t) where, {
    required bool newestFirst,
  }) =>
      (_db.select(_db.vocab)
            ..where((t) => t.deleted.equals(false) & where(t))
            ..orderBy([
              (t) => newestFirst
                  ? OrderingTerm.desc(t.createdAt)
                  : OrderingTerm.asc(t.createdAt),
              (t) => newestFirst
                  ? OrderingTerm.desc(t.id)
                  : OrderingTerm.asc(t.id),
            ]))
          .watch()
          .map((rows) => rows.map(_card).toList());

  @override
  Stream<List<VocabCard>> watchAll() =>
      _watch((t) => const Constant(true), newestFirst: true);

  @override
  Stream<List<VocabCard>> watchBook(String bookId) =>
      _watch((t) => t.bookId.equals(bookId), newestFirst: true);

  @override
  Stream<List<VocabCard>> watchLemma(String lemma) =>
      _watch((t) => t.lemma.equals(lemma), newestFirst: false);

  @override
  Stream<Set<String>> watchSavedForms() =>
      (_db.select(_db.vocab)..where((t) => t.deleted.equals(false)))
          .watch()
          .map(
            (rows) => {
              for (final r in rows) ...[
                (r.lemma ?? r.word).toLowerCase(),
                r.word.toLowerCase(),
              ],
            },
          )
          .distinct(_sameSet);
}
