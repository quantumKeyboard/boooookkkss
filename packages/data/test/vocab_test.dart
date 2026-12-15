import 'dart:async';

import 'package:data/data.dart';
import 'package:data/src/database.dart' show debugDatabaseOf;
import 'package:domain/domain.dart';
import 'package:test/test.dart';

final class _RecordingSink implements OpSink {
  final ops = <(String, String, Map<String, Object?>)>[];
  @override
  Future<void> append(String table, String rowId, Map<String, Object?> row) {
    ops.add((table, rowId, row));
    return Future.value();
  }
}

void main() {
  late AppDatabase db;
  late _RecordingSink sink;
  late String bookA;
  late String bookB;

  const snapshot = VocabSnapshot(
    senses: [
      VocabSense(pos: 'verb', gloss: 'move fast', synonyms: ['dash']),
    ],
  );

  TextRange range(String bookId, int chapter, int start, int end) => TextRange(
    start: Anchor(bookId: bookId, chapter: chapter, offset: start),
    end: Anchor(bookId: bookId, chapter: chapter, offset: end),
    quote: 'Running',
    prefix: 'before ',
    suffix: ' after',
  );

  Future<String> openBook(String hash) async => (await db.books.ensureOpened(
    partialHash: hash,
    format: BookFormat.epub,
    localPath: '/$hash.epub',
    sizeBytes: 1,
  )).id;

  setUp(() async {
    sink = _RecordingSink();
    db = AppDatabase.inMemory(opSink: sink);
    bookA = await openBook('ha');
    bookB = await openBook('hb');
  });
  tearDown(() => db.close());

  test('add stores a card with its range, sentence and snapshot', () async {
    final card = await db.vocab.add(
      word: 'Running',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 2, 10, 17),
      sentence: 'Running late again.',
      snapshot: snapshot,
    );
    expect(card.id, hasLength(36));
    expect(card.word, 'Running');
    expect(card.lemma, 'run');
    final all = await db.vocab.watchAll().first;
    expect(all, [card]);
    expect(all.single.range, range(bookA, 2, 10, 17));
    expect(all.single.snapshot, snapshot);
    expect(all.single.createdAt.isUtc, isTrue);
  });

  test('a card without a book or a snapshot is allowed', () async {
    final c = await db.vocab.add(word: 'Serendipity', lemma: 'serendipity');
    final back = (await db.vocab.watchAll().first).single;
    expect(back, c);
    expect(back.bookId, isNull);
    expect(back.range, isNull);
    expect(back.snapshot, isNull);
  });

  test('the same lemma at the same anchor is one card', () async {
    final first = await db.vocab.add(
      word: 'Running',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 2, 10, 17),
      sentence: 's',
    );
    final again = await db.vocab.add(
      word: 'running',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 2, 10, 17),
      sentence: 's',
    );
    expect(again.id, first.id);
    expect(await db.vocab.watchAll().first, hasLength(1));
    // another place, another book, another lemma: new cards
    await db.vocab.add(
      word: 'ran',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 2, 90, 93),
    );
    await db.vocab.add(
      word: 'Running',
      lemma: 'run',
      bookId: bookB,
      range: range(bookB, 2, 10, 17),
    );
    await db.vocab.add(
      word: 'Running',
      lemma: 'running',
      bookId: bookA,
      range: range(bookA, 2, 10, 17),
    );
    expect(await db.vocab.watchAll().first, hasLength(4));
  });

  test(
    'without an anchor the same sentence in the same book is one card',
    () async {
      final a = await db.vocab.add(
        word: 'x',
        lemma: 'x',
        bookId: bookA,
        sentence: 'An x here.',
      );
      final b = await db.vocab.add(
        word: 'x',
        lemma: 'x',
        bookId: bookA,
        sentence: 'An x here.',
      );
      final c = await db.vocab.add(
        word: 'x',
        lemma: 'x',
        bookId: bookA,
        sentence: 'Another x.',
      );
      expect(b.id, a.id);
      expect(c.id, isNot(a.id));
      // a lookup with neither book nor sentence is not collapsed with a book-bound one
      final d = await db.vocab.add(word: 'x', lemma: 'x');
      expect(d.id, isNot(a.id));
    },
  );

  test('delete is a tombstone; a deleted card can be saved again', () async {
    final c = await db.vocab.add(
      word: 'ran',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 1, 1, 4),
    );
    await db.vocab.delete(c.id);
    expect(await db.vocab.watchAll().first, isEmpty);
    final row = await debugDatabaseOf(db)
        .select(debugDatabaseOf(db).vocab)
        .getSingle();
    expect(row.deleted, isTrue);
    final again = await db.vocab.add(
      word: 'ran',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 1, 1, 4),
    );
    expect(again.id, isNot(c.id));
    expect(await db.vocab.watchAll().first, [again]);
    await db.vocab.delete('no-such-id'); // nothing happens
  });

  test('watchAll is newest first; watchBook and watchLemma filter', () async {
    final a = await db.vocab.add(
      word: 'Run',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 1, 1, 4),
    );
    await Future<void>.delayed(const Duration(milliseconds: 3));
    final b = await db.vocab.add(
      word: 'ran',
      lemma: 'run',
      bookId: bookB,
      range: range(bookB, 1, 5, 8),
    );
    await Future<void>.delayed(const Duration(milliseconds: 3));
    final c = await db.vocab.add(
      word: 'mice',
      lemma: 'mouse',
      bookId: bookA,
      range: range(bookA, 3, 5, 9),
    );
    expect((await db.vocab.watchAll().first).map((e) => e.id), [
      c.id,
      b.id,
      a.id,
    ]);
    expect((await db.vocab.watchBook(bookA).first).map((e) => e.id), [
      c.id,
      a.id,
    ]);
    expect((await db.vocab.watchLemma('run').first).map((e) => e.id), [
      a.id,
      b.id,
    ], reason: 'oldest first');
    expect(await db.vocab.watchLemma('nothing').first, isEmpty);
  });

  test(
    'watchSavedForms: lemmas and surface forms, lower-case, live cards only',
    () async {
      final forms = <Set<String>>[];
      final sub = db.vocab.watchSavedForms().listen(forms.add);
      await pumpEventQueue();
      expect(forms.last, isEmpty);
      final c = await db.vocab.add(
        word: 'Running',
        lemma: 'run',
        bookId: bookA,
        range: range(bookA, 1, 1, 8),
      );
      await pumpEventQueue();
      expect(forms.last, {'run', 'running'});
      await db.vocab.add(word: 'Mice', lemma: 'mouse');
      await pumpEventQueue();
      expect(forms.last, {'run', 'running', 'mouse', 'mice'});
      await db.vocab.delete(c.id);
      await pumpEventQueue();
      expect(forms.last, {'mouse', 'mice'});
      await sub.cancel();
    },
  );

  test('watchSavedForms does not repeat an unchanged set', () async {
    await db.vocab.add(
      word: 'Run',
      lemma: 'run',
      bookId: bookA,
      range: range(bookA, 1, 1, 4),
    );
    final forms = <Set<String>>[];
    final sub = db.vocab.watchSavedForms().listen(forms.add);
    await pumpEventQueue();
    await db.vocab.add(
      word: 'run',
      lemma: 'run',
      bookId: bookB,
      range: range(bookB, 1, 1, 4),
    );
    await pumpEventQueue();
    expect(forms, hasLength(1));
    await sub.cancel();
  });

  test('changes emits the lemma of every card added or deleted', () async {
    final seen = <String>[];
    final sub = db.vocab.changes.listen(seen.add);
    final c = await db.vocab.add(word: 'Mice', lemma: 'mouse');
    await db.vocab.add(word: 'Mice', lemma: 'mouse'); // duplicate: no change
    await db.vocab.delete(c.id);
    await pumpEventQueue();
    expect(seen, ['mouse', 'mouse']);
    await sub.cancel();
  });

  test('every write goes through the op sink', () async {
    final c = await db.vocab.add(
      word: 'Mice',
      lemma: 'mouse',
      bookId: bookA,
      range: range(bookA, 1, 1, 5),
      snapshot: snapshot,
    );
    await db.vocab.delete(c.id);
    final ops = sink.ops.where((o) => o.$1 == 'vocab').toList();
    expect(ops, hasLength(2));
    expect(ops.first.$2, c.id);
    expect(ops.first.$3['lemma'], 'mouse');
    expect(ops.first.$3['chapter'], 1);
    expect(ops.last.$3, {'id': c.id, 'deleted': true});
  });

  test('card ids are UUIDv7 and sort by time', () async {
    final a = await db.vocab.add(word: 'a', lemma: 'a');
    // UUIDv7 orders by millisecond; within one the random bits decide.
    await Future<void>.delayed(const Duration(milliseconds: 3));
    final b = await db.vocab.add(word: 'b', lemma: 'b');
    expect(a.id[14], '7');
    expect(a.id.compareTo(b.id), lessThan(0));
  });
}
