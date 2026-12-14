import 'dart:async';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:test/test.dart';

final class _RecordingSink implements OpSink {
  final ops = <(String, String)>[];

  @override
  Future<void> append(
    String table,
    String rowId,
    Map<String, Object?> row,
  ) async => ops.add((table, rowId));
}

void main() {
  late AppDatabase db;
  late _RecordingSink sink;

  setUp(() {
    sink = _RecordingSink();
    db = AppDatabase.inMemory(opSink: sink);
  });
  tearDown(() => db.close());

  Future<Book> open(String hash, {String? title, String path = '/b.epub'}) =>
      db.books.ensureOpened(
        partialHash: hash,
        format: BookFormat.epub,
        localPath: path,
        sizeBytes: 1234,
        title: title,
      );

  group('BooksRepo', () {
    test('ensureOpened makes a UUIDv7 book once per hash', () async {
      final a = await open('h1', title: 'Emma');
      expect(a.id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-')));
      expect(a.partialHash, 'h1');
      expect(a.format, BookFormat.epub);
      expect(a.title, 'Emma');
      expect(a.lastOpenedAt, isNotNull);

      final again = await open(
        'h1',
        path: '/moved/b.epub',
      ); // no title: keeps 'Emma'
      expect(again.id, a.id);
      expect(again.title, 'Emma');
      expect(again.addedAt, a.addedAt);
      expect(await db.books.localPath(a.id), '/moved/b.epub');
      expect(await db.books.byId(a.id), again);

      final other = await open('h2');
      expect(other.id, isNot(a.id));
      expect(await db.books.byId('nope'), isNull);
      expect(await db.books.localPath('nope'), isNull);
    });

    test('watchRecent lists opened books, latest first, and updates', () async {
      final seen = <List<String?>>[];
      final sub = db.books
          .watchRecent(limit: 2)
          .listen((l) => seen.add([for (final b in l) b.title]));
      addTearDown(sub.cancel);
      await open('h1', title: 'A');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await open('h2', title: 'B');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await open('h3', title: 'C');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await open('h1');
      await pumpEventQueue();
      expect(seen.last, ['A', 'C']);
      expect(seen.first, isEmpty);
    });

    test('writes to books are sent to the op sink', () async {
      final b = await open('h1');
      expect(sink.ops, contains(('books', b.id)));
    });
  });

  group('ProgressRepo', () {
    test('save, get and watch one row per book', () async {
      final b = await open('h1');
      expect(await db.progress.get(b.id), isNull);
      final updates = <BookProgress?>[];
      final sub = db.progress.watch(b.id).listen(updates.add);
      addTearDown(sub.cancel);

      final p1 = BookProgress(
        anchor: Anchor(bookId: b.id, chapter: 2, offset: 40),
        percent: 0.25,
        updatedAt: DateTime.utc(2026, 12, 14, 10),
      );
      await db.progress.save(p1);
      final p2 = BookProgress(
        anchor: Anchor(bookId: b.id, chapter: 3, offset: 7),
        percent: 0.3,
        updatedAt: DateTime.utc(2026, 12, 14, 11),
      );
      await db.progress.save(p2);
      expect(await db.progress.get(b.id), p2);
      await pumpEventQueue();
      expect(updates.first, isNull);
      expect(updates.last, p2);
      expect(sink.ops, contains(('progress', b.id)));
    });
  });

  group('SettingsRepo', () {
    test('put, get and watch', () async {
      expect(await db.settings.get('k'), isNull);
      final updates = <String?>[];
      final sub = db.settings.watch('k').listen(updates.add);
      addTearDown(sub.cancel);
      await db.settings.put('k', 'v1');
      await db.settings.put('k', 'v2');
      await db.settings.put('other', 'x');
      expect(await db.settings.get('k'), 'v2');
      await pumpEventQueue();
      expect(updates.first, isNull);
      expect(updates.last, 'v2');
      expect(sink.ops, contains(('settings', 'k')));
    });
  });

  group('LayoutCacheRepo', () {
    ChapterPages pages(int chapter, double bottom) => ChapterPages(
      chapter: chapter,
      firstPage: chapter * 3,
      pages: [PageExtent(firstOffset: 0, contentTop: 0, contentBottom: bottom)],
    );

    test('put/get by book, signature and chapter; nothing is synced', () async {
      final b = await open('h1');
      sink.ops.clear();
      final cache = db.layoutCache;
      expect(
        await cache.get(bookId: b.id, signature: 's1', chapter: 0),
        isNull,
      );
      await cache.put(bookId: b.id, signature: 's1', pages: pages(0, 100));
      await cache.put(bookId: b.id, signature: 's1', pages: pages(1, 200));
      await cache.put(bookId: b.id, signature: 's1', pages: pages(1, 250));
      expect(
        await cache.get(bookId: b.id, signature: 's1', chapter: 1),
        pages(1, 250),
      );
      expect(
        await cache.get(bookId: b.id, signature: 's2', chapter: 1),
        isNull,
      );
      expect(sink.ops, isEmpty);
    });

    test('prune keeps the most recently written signatures', () async {
      final b = await open('h1');
      final c = await open('h2');
      final cache = db.layoutCache;
      for (final sig in ['s1', 's2', 's3', 's4']) {
        await cache.put(bookId: b.id, signature: sig, pages: pages(0, 1));
        await Future<void>.delayed(const Duration(milliseconds: 3));
      }
      await cache.put(
        bookId: b.id,
        signature: 's1',
        pages: pages(1, 1),
      ); // s1 is fresh again
      await cache.put(bookId: c.id, signature: 's2', pages: pages(0, 1));
      await cache.prune(bookId: b.id, keep: 2);
      Future<bool> has(String book, String sig, int ch) async =>
          await cache.get(bookId: book, signature: sig, chapter: ch) != null;
      expect(
        await has(b.id, 's1', 0),
        isTrue,
      ); // same signature as the fresh write
      expect(await has(b.id, 's1', 1), isTrue);
      expect(await has(b.id, 's4', 0), isTrue);
      expect(await has(b.id, 's3', 0), isFalse);
      expect(await has(b.id, 's2', 0), isFalse);
      expect(await has(c.id, 's2', 0), isTrue); // another book is untouched
    });
  });
}
