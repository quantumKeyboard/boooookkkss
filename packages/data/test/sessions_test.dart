import 'dart:typed_data';

import 'package:data/data.dart';
import 'package:data/src/database.dart' show debugDatabaseOf;
import 'package:domain/domain.dart';
import 'package:test/test.dart';

final class _Sink implements OpSink {
  final ops = <(String, String, Map<String, Object?>)>[];
  @override
  Future<void> append(
    String table,
    String rowId,
    Map<String, Object?> row,
  ) async => ops.add((table, rowId, row));
}

ReadingSession s(
  String id, {
  String book = 'b1',
  int active = 60,
  int start = 1000,
  int end = 5000,
  int chars = 0,
  bool deleted = false,
}) => ReadingSession(
  id: id,
  bookId: book,
  deviceId: 'd1',
  startedAt: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
  endedAt: DateTime.fromMillisecondsSinceEpoch(end, isUtc: true),
  activeSeconds: active,
  charsRead: chars,
  deleted: deleted,
);

Future<String> addBook(AppDatabase db, String hash) async =>
    (await db.books.ensureOpened(
      partialHash: hash,
      format: BookFormat.epub,
      localPath: '/$hash.epub',
      sizeBytes: 1,
    )).id;

void main() {
  late _Sink sink;
  late AppDatabase db;
  late String b1, b2;

  setUp(() async {
    sink = _Sink();
    db = AppDatabase.inMemory(opSink: sink);
    b1 = await addBook(db, 'h1');
    b2 = await addBook(db, 'h2');
    sink.ops.clear();
  });
  tearDown(() => db.close());

  group('SessionsRepo', () {
    test('save then watch, newest first, across books', () async {
      await db.sessions.save(s('a', book: b1, start: 1000));
      await db.sessions.save(s('b', book: b2, start: 3000));
      await db.sessions.save(s('c', book: b1, start: 2000));
      final all = await db.sessions.watchAll().first;
      expect(all.map((x) => x.id), ['b', 'c', 'a']);
      final one = await db.sessions.watchBook(b1).first;
      expect(one.map((x) => x.id), ['c', 'a']);
      expect(all.first.startedAt.isUtc, isTrue);
    });

    test('the stream re-emits on a checkpoint and on the final save', () async {
      final seen = <int>[];
      final sub = db.sessions.watchAll().listen(
        (l) => seen.add(l.isEmpty ? -1 : l.first.activeSeconds),
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.sessions.save(s('a', book: b1, active: 30), emitOp: false);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await db.sessions.save(s('a', book: b1, active: 90, end: 9000));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await sub.cancel();
      expect(seen, containsAllInOrder([-1, 30, 90]));
    });

    test('a smaller save never replaces a larger row', () async {
      await db.sessions.save(s('a', book: b1, active: 90, chars: 900));
      await db.sessions.save(s('a', book: b1, active: 30, chars: 100));
      final r = (await db.sessions.watchAll().first).single;
      expect(r.activeSeconds, 90);
      expect(r.charsRead, 900);
    });

    test('ops: only when asked, with the merged row', () async {
      await db.sessions.save(s('a', book: b1, active: 30), emitOp: false);
      expect(sink.ops, isEmpty);
      await db.sessions.save(s('a', book: b1, active: 90));
      expect(sink.ops.length, 1);
      expect(sink.ops.single.$1, 'sessions');
      expect(sink.ops.single.$2, 'a');
      expect(sink.ops.single.$3['activeSeconds'], 90);
      await db.sessions.save(
        s('a', book: b1, active: 10),
      ); // smaller: op carries the kept row
      expect(sink.ops.last.$3['activeSeconds'], 90);
    });

    test('tombstoned rows are hidden', () async {
      await db.sessions.save(s('a', book: b1));
      await db.sessions.save(s('a', book: b1, deleted: true));
      expect(await db.sessions.watchAll().first, isEmpty);
    });

    test(
      'a tombstone survives a later, larger save of the same id (T726)',
      () async {
        await db.sessions.save(s('a', book: b1, active: 600));
        await db.sessions.save(s('a', book: b1, active: 600, deleted: true));
        // Another device's checkpoint of the same session arrives later and is bigger.
        await db.sessions.save(s('a', book: b1, active: 900, end: 9000));
        expect(await db.sessions.watchAll().first, isEmpty);
        expect(await db.sessions.watchBook(b1).first, isEmpty);
      },
    );

    test('rows carry the device id they were saved with', () async {
      await db.sessions.save(s('a', book: b1));
      expect((await db.sessions.watchAll().first).single.deviceId, 'd1');
    });
  });

  group('ChapterLengthsRepo', () {
    test(
      'nothing, then partial, then complete (sets charCount, no op)',
      () async {
        expect(await db.chapterLengths.get(b1), isNull);
        final seen = <ChapterLengths?>[];
        final sub = db.chapterLengths.watchComplete(b1).listen(seen.add);
        await Future<void>.delayed(const Duration(milliseconds: 20));

        await db.chapterLengths.save(
          b1,
          ChapterLengths([10, 20]),
          complete: false,
        );
        final part = (await db.chapterLengths.get(b1))!;
        expect(part.complete, isFalse);
        expect(part.lengths.total, 30);
        expect((await db.books.byId(b1)), isNotNull);

        await db.chapterLengths.save(
          b1,
          ChapterLengths([10, 20, 30]),
          complete: true,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await sub.cancel();
        expect(seen.last, ChapterLengths([10, 20, 30]));
        expect(seen.first, isNull);
        expect(sink.ops.where((o) => o.$1 == 'books'), isEmpty);
        final row = await (debugDatabaseOf(
          db,
        ).select(debugDatabaseOf(db).books)).get();
        expect(row.firstWhere((r) => r.id == b1).charCount, 60);
      },
    );

    test('a corrupt blob reads as missing', () async {
      final raw = debugDatabaseOf(db);
      await raw.customStatement(
        'INSERT INTO book_chapter_lengths (book_id, chapter_count, lengths, complete) VALUES (?, 1, ?, 1)',
        [
          b1,
          Uint8List.fromList([9, 9]),
        ],
      );
      expect(await db.chapterLengths.get(b1), isNull);
      expect(await db.chapterLengths.watchComplete(b1).first, isNull);
    });
  });
}
