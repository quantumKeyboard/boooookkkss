import 'dart:async';

import 'package:data/data.dart';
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
  late String bookId;

  TextRange range(int c, int s, int ec, int e, {String quote = 'q'}) =>
      TextRange(
        start: Anchor(bookId: bookId, chapter: c, offset: s),
        end: Anchor(bookId: bookId, chapter: ec, offset: e),
        quote: quote,
        prefix: 'p',
        suffix: 's',
      );

  setUp(() async {
    sink = _RecordingSink();
    db = AppDatabase.inMemory(opSink: sink);
    final book = await db.books.ensureOpened(
      partialHash: 'h1',
      format: BookFormat.epub,
      localPath: '/b.epub',
      sizeBytes: 1,
    );
    bookId = book.id;
  });

  tearDown(() => db.close());

  test('add stores every field and reads it back', () async {
    final a = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.note,
      range: range(2, 10, 2, 20, quote: 'hello'),
      color: HighlightColor.blue,
      note: 'my note',
    );
    expect(a.id, isNotEmpty);
    final all = await db.annotations.watchBook(bookId).first;
    expect(all, [a]);
    expect(all.single.range.quote, 'hello');
    expect(all.single.range.prefix, 'p');
    expect(all.single.note, 'my note');
    expect(all.single.color, HighlightColor.blue);
    expect(sink.ops.last.$1, 'annotations');
  });

  test(
    'update changes colour, note, kind and range; delete tombstones',
    () async {
      final a = await db.annotations.add(
        bookId: bookId,
        kind: AnnotationKind.highlight,
        range: range(0, 1, 0, 5),
      );
      final changed = a.copyWith(
        color: HighlightColor.pink,
        kind: AnnotationKind.note,
        note: 'n',
        range: range(0, 3, 0, 7),
      );
      await db.annotations.update(changed);
      final got = (await db.annotations.watchBook(bookId).first).single;
      expect(got.color, HighlightColor.pink);
      expect(got.kind, AnnotationKind.note);
      expect(got.note, 'n');
      expect(got.range.start.offset, 3);
      expect(got.updatedAt.isBefore(a.updatedAt), isFalse);

      await db.annotations.delete(a.id);
      expect(await db.annotations.watchBook(bookId).first, isEmpty);
      expect(await db.annotations.watchChapter(bookId, 0).first, isEmpty);
      expect(sink.ops.last.$3['deleted'], true);
    },
  );

  test('watchChapter includes ranges crossing the chapter, by start', () async {
    final inside = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(3, 50, 3, 60),
    );
    final crossing = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(1, 5, 4, 2),
    );
    await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(5, 0, 5, 1),
    );
    final ch3 = await db.annotations.watchChapter(bookId, 3).first;
    expect(ch3.map((a) => a.id), [crossing.id, inside.id]);
    final ch5 = await db.annotations.watchChapter(bookId, 5).first;
    expect(ch5, hasLength(1));
  });

  test('watchBook orders by start, then createdAt', () async {
    final late = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.bookmark,
      range: range(4, 0, 4, 0),
    );
    final early = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(1, 9, 1, 12),
    );
    final mid = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(1, 30, 1, 40),
    );
    final list = await db.annotations.watchBook(bookId).first;
    expect(list.map((a) => a.id), [early.id, mid.id, late.id]);
  });

  test('watchChapter streams new writes', () async {
    final seen = <int>[];
    final sub = db.annotations
        .watchChapter(bookId, 0)
        .listen((l) => seen.add(l.length));
    await pumpEventQueue();
    await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(0, 0, 0, 1),
    );
    await pumpEventQueue();
    await sub.cancel();
    expect(seen.first, 0);
    expect(seen.last, 1);
  });

  test('changes emits the book id of every write', () async {
    final ids = <String>[];
    final sub = db.annotations.changes.listen(ids.add);
    final a = await db.annotations.add(
      bookId: bookId,
      kind: AnnotationKind.highlight,
      range: range(0, 0, 0, 1),
    );
    await db.annotations.update(a.copyWith(color: HighlightColor.green));
    await db.annotations.delete(a.id);
    await pumpEventQueue();
    await sub.cancel();
    expect(ids, [bookId, bookId, bookId]);
  });

  group('watchAll', () {
    test(
      'every live annotation of every book, newest updatedAt first',
      () async {
        final other = await db.books.ensureOpened(
          partialHash: 'h2',
          format: BookFormat.pdf,
          localPath: '/c.pdf',
          sizeBytes: 1,
        );
        final first = await db.annotations.add(
          bookId: bookId,
          kind: AnnotationKind.highlight,
          range: range(0, 1, 0, 5),
        );
        final second = await db.annotations.add(
          bookId: other.id,
          kind: AnnotationKind.note,
          range: TextRange(
            start: Anchor(bookId: other.id, chapter: 4, offset: 0),
            end: Anchor(bookId: other.id, chapter: 4, offset: 3),
            quote: 'abc',
          ),
          note: 'n',
        );
        final third = await db.annotations.add(
          bookId: bookId,
          kind: AnnotationKind.bookmark,
          range: range(9, 0, 9, 0),
        );
        expect(
          [for (final a in await db.annotations.watchAll().first) a.id],
          [third.id, second.id, first.id],
        );

        // An update moves it to the front.
        await db.annotations.update(first.copyWith(note: 'edited'));
        expect(
          [for (final a in await db.annotations.watchAll().first) a.id],
          [first.id, third.id, second.id],
        );
      },
    );

    test('a deleted annotation is gone, and the stream emits again', () async {
      final a = await db.annotations.add(
        bookId: bookId,
        kind: AnnotationKind.highlight,
        range: range(0, 1, 0, 5),
      );
      final emissions = <List<String>>[];
      final sub = db.annotations.watchAll().listen(
        (list) => emissions.add([for (final x in list) x.id]),
      );
      await pumpEventQueue();
      expect(emissions.last, [a.id]);
      await db.annotations.delete(a.id);
      await pumpEventQueue();
      expect(emissions.last, isEmpty);
      await sub.cancel();
    });

    test('empty when nothing was ever annotated', () async {
      expect(await db.annotations.watchAll().first, isEmpty);
    });
  });
}
