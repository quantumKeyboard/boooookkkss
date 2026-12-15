import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:data/data.dart';
import 'package:data/src/database.dart' show BookRow, debugDatabaseOf;
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../reader/fakes.dart';

/// A document that reports a chapter count only after a layout, as a reflowable book does.
final class _LateCountDoc extends FakeBookDocument {
  _LateCountDoc({
    super.chapters,
    this.textLayer = true,
    this.failures = const {},
  });

  final bool textLayer;
  var laidOut = false;
  final Map<int, int> failures; // chapter -> times it throws
  final calls = <int>[];

  @override
  DocInfo get info => DocInfo(
    format: BookFormat.epub,
    reflowable: true,
    chapterCount: laidOut ? chapters : 0,
    pageCount: laidOut ? pageCount : 0,
    hasTextLayer: textLayer,
  );

  @override
  Future<int> layout(LayoutParams p) async {
    laidOut = true;
    return super.layout(p);
  }

  @override
  Future<int> chapterLength(int chapter) async {
    calls.add(chapter);
    final left = failures[chapter] ?? 0;
    if (left > 0) {
      failures[chapter] = left - 1;
      throw ReaderException(ReaderError.internal, 'chapter $chapter');
    }
    return 100 + chapter;
  }

  @override
  Future<void> close() async => closed = true;
}

void main() {
  late AppDatabase db;
  late String bookId;

  setUp(() async {
    db = AppDatabase.inMemory();
    bookId = (await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/b.epub',
      sizeBytes: 1,
    )).id;
  });
  tearDown(() => db.close());

  ChapterLengthsScanner scanner(FakeReaderEngine e, {int saveEvery = 25}) =>
      ChapterLengthsScanner(
        engine: e,
        repo: db.chapterLengths,
        startDelay: Duration.zero,
        pause: Duration.zero,
        saveEvery: saveEvery,
      );

  test(
    'learns the chapter count by laying out, saves a complete table',
    () async {
      late _LateCountDoc doc;
      final engine = FakeReaderEngine(
        make: (_) => doc = _LateCountDoc(chapters: 5),
      );
      expect(
        await scanner(engine)
            .scan(bookId: bookId, path: '/b.epub', cancelled: () => false),
        isTrue,
      );
      final saved = (await db.chapterLengths.get(bookId))!;
      expect(saved.complete, isTrue);
      expect(saved.lengths.lengths, [100, 101, 102, 103, 104]);
      expect(doc.layouts.single.pageWidthPt, 400);
      expect(doc.closed, isTrue);
      expect((await debugBook(db, bookId)).charCount, 510);
    },
  );

  test('a complete table is left alone: the book is not even opened', () async {
    await db.chapterLengths.save(
      bookId,
      ChapterLengths([1, 2]),
      complete: true,
    );
    final engine = FakeReaderEngine(make: (_) => _LateCountDoc());
    expect(
      await scanner(engine)
          .scan(bookId: bookId, path: '/b', cancelled: () => false),
      isTrue,
    );
    expect(engine.opened, isEmpty);
  });

  test(
    'cancel saves the partial table; the next scan resumes from it',
    () async {
      final docs = <_LateCountDoc>[];
      final engine = FakeReaderEngine(
        make: (_) {
          final d = _LateCountDoc(chapters: 10);
          docs.add(d);
          return d;
        },
      );
      final done = await scanner(engine, saveEvery: 100).scan(
        bookId: bookId,
        path: '/b',
        cancelled: () => docs.isNotEmpty && docs.last.calls.length >= 4,
      );
      expect(done, isFalse);
      final part = (await db.chapterLengths.get(bookId))!;
      expect(part.complete, isFalse);
      expect(part.lengths.chapterCount, 4);
      expect(docs.first.closed, isTrue);

      expect(
        await scanner(engine)
            .scan(bookId: bookId, path: '/b', cancelled: () => false),
        isTrue,
      );
      expect(docs.last.calls, [4, 5, 6, 7, 8, 9]); // only the missing chapters
      expect((await db.chapterLengths.get(bookId))!.lengths.lengths, [
        for (var i = 0; i < 10; i++) 100 + i,
      ]);
    },
  );

  test('saves a partial table every saveEvery chapters', () async {
    final saved = <int>[];
    final engine = FakeReaderEngine(make: (_) => _LateCountDoc(chapters: 7));
    final repo = _Spy(db.chapterLengths, saved);
    await ChapterLengthsScanner(
      engine: engine,
      repo: repo,
      startDelay: Duration.zero,
      pause: Duration.zero,
      saveEvery: 3,
    ).scan(bookId: bookId, path: '/b', cancelled: () => false);
    expect(saved, [3, 6, 7]); // partial, partial, complete
  });

  test('a book without a text layer gets an all-zero complete table', () async {
    final engine = FakeReaderEngine(
      make: (_) => _LateCountDoc(chapters: 3, textLayer: false),
    );
    await scanner(engine)
        .scan(bookId: bookId, path: '/b', cancelled: () => false);
    final saved = (await db.chapterLengths.get(bookId))!;
    expect(saved.complete, isTrue);
    expect(saved.lengths.lengths, [0, 0, 0]);
  });

  test('a chapter that fails once is retried; one that always fails counts as empty', () async {
    final engine = FakeReaderEngine(
      make: (_) => _LateCountDoc(chapters: 3, failures: {0: 1, 2: 5}),
    );
    await scanner(engine)
        .scan(bookId: bookId, path: '/b', cancelled: () => false);
    expect((await db.chapterLengths.get(bookId))!.lengths.lengths, [
      100,
      101,
      0,
    ]);
  });
}

Future<BookRow> debugBook(AppDatabase db, String id) async {
  final raw = debugDatabaseOf(db);
  return (raw.select(raw.books)..where((b) => b.id.equals(id))).getSingle();
}

final class _Spy implements ChapterLengthsRepo {
  _Spy(this.inner, this.saved);
  final ChapterLengthsRepo inner;
  final List<int> saved;
  @override
  Future<({ChapterLengths lengths, bool complete})?> get(String id) =>
      inner.get(id);
  @override
  Stream<ChapterLengths?> watchComplete(String id) => inner.watchComplete(id);
  @override
  Future<void> save(String id, ChapterLengths l, {required bool complete}) {
    saved.add(l.chapterCount);
    return inner.save(id, l, complete: complete);
  }
}
