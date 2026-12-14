// Builds libreader for the host on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'dart:io';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indexer/indexer.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';
import 'package:reader_ffi/src/root_ffi.dart';

import 'support/host_libreader.dart';

/// Counts opens, and engine starts and disposals, around the real engine.
final class CountingEngine implements ReaderEngine {
  CountingEngine(this.inner, this.log);

  final ReaderEngine inner;
  final Counters log;

  @override
  Future<BookDocument> open(String path) {
    log.opens++;
    return inner.open(path);
  }

  @override
  Future<void> registerFont({
    required String family,
    required String path,
    bool bold = false,
    bool italic = false,
  }) => inner.registerFont(
    family: family,
    path: path,
    bold: bold,
    italic: italic,
  );

  @override
  Future<void> dispose() {
    log.disposed++;
    return inner.dispose();
  }
}

class Counters {
  int started = 0, opens = 0, disposed = 0;
}

void main() {
  late Directory tmp, lib, covers;
  late AppDatabase db;
  late Counters log;
  late LibraryIndexer indexer;
  late WatchedRoot root;

  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    debugRootFfiBudget = hostTestRootFfiBudget;
  });

  void put(String fixture, String rel) {
    final f = File('${lib.path}/$rel')..createSync(recursive: true);
    f.writeAsBytesSync(File('${fixturesDir.path}/$fixture').readAsBytesSync());
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bk_idx');
    lib = Directory('${tmp.path}/books')..createSync();
    covers = Directory('${tmp.path}/covers');
    db = AppDatabase.inMemory();
    log = Counters();
    indexer = await LibraryIndexer.start(
      library: db.library,
      coversDir: covers.path,
      config: const IndexerConfig(
        probeEngines: 2,
        debounce: Duration(milliseconds: 200),
      ),
      engineFactory: () async {
        log.started++;
        return CountingEngine(await ReaderEngine.start(workerThreads: 2), log);
      },
    );
    root = await db.library.addRoot(
      kind: RootKind.folder,
      path: lib.path,
      displayName: 'Books',
    );
  });

  tearDown(() async {
    await indexer.dispose();
    await db.close();
    tmp.deleteSync(recursive: true);
  });

  Future<List<LibraryEntry>> entries() => db.library.watchEntries().first;

  test('indexes nested folders into books with shelves and covers', () async {
    put('pride-and-prejudice.epub', 'pp.epub');
    put('alice-in-wonderland.epub', 'Fiction/Classics/alice.epub');
    put('text-outline.pdf', 'Docs/outline.pdf');
    put('story.fb2', 'Fiction/story.fb2');
    final report = await indexer.scan(root);
    expect(report.found, 4);
    expect(report.added, 4);
    expect(report.errors, isEmpty);
    final all = await entries();
    expect(all, hasLength(4));
    final byShelf = {for (final e in all) e.book.shelfPath: e.book};
    expect(byShelf.keys.toSet(), {'', 'Fiction/Classics', 'Docs', 'Fiction'});
    for (final e in all) {
      expect(e.book.coverPath, isNotNull);
      expect(File('${covers.path}/${e.book.coverPath}').existsSync(), isTrue);
      expect(e.presence, BookPresence.local);
      expect(e.book.title, isNotEmpty);
    }
    final shelves = await db.library.watchShelves().first;
    expect(shelves.map((s) => s.shelf.shelfPath).toSet(), {
      '',
      'Fiction/Classics',
      'Docs',
      'Fiction',
    });
  });

  test('an unchanged rescan opens nothing', () async {
    put('pride-and-prejudice.epub', 'a.epub');
    put('story.fb2', 'S/b.fb2');
    await indexer.scan(root);
    final opens = log.opens;
    final again = await indexer.scan(root);
    expect(again.unchanged, 2);
    expect(again.added + again.moved + again.updated + again.gone, 0);
    expect(log.opens, opens);
  });

  test('moving and renaming a file keep the book id and progress', () async {
    put('pride-and-prejudice.epub', 'Fiction/pp.epub');
    await indexer.scan(root);
    final before = (await entries()).single.book;
    await db.progress.save(
      BookProgress(
        anchor: Anchor(bookId: before.id, chapter: 2, offset: 10),
        percent: 0.3,
        updatedAt: DateTime.utc(2026),
      ),
    );
    final opens = log.opens;

    Directory('${lib.path}/Classics').createSync();
    File('${lib.path}/Fiction/pp.epub')
        .renameSync('${lib.path}/Classics/Pride.epub');
    final report = await indexer.scan(root);
    expect(report.moved, 1);
    expect(report.added, 0);
    expect(report.gone, 0);
    expect(log.opens, opens, reason: 'a move needs no open');
    final after = (await entries()).single;
    expect(after.book.id, before.id);
    expect(after.book.shelfPath, 'Classics');
    expect(after.percent, 0.3);
    expect(after.presence, BookPresence.local);
    expect(
      await db.books.localPath(before.id),
      '${lib.path}\\Classics\\Pride.epub'.replaceAll(
        '\\',
        Platform.pathSeparator,
      ),
    );
  });

  test('a deleted file is cloud-only and comes back local', () async {
    put('story.fb2', 'a.fb2');
    put('comic.cbz', 'b.cbz');
    await indexer.scan(root);
    final gone = File('${lib.path}/a.fb2');
    final bytes = gone.readAsBytesSync();
    gone.deleteSync();
    final report = await indexer.scan(root);
    expect(report.gone, 1);
    var all = await entries();
    expect(all, hasLength(2));
    expect(all.where((e) => e.presence == BookPresence.cloud), hasLength(1));
    final id = all.firstWhere((e) => e.presence == BookPresence.cloud).book.id;

    File('${lib.path}/back/a.fb2')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    final back = await indexer.scan(root);
    expect(back.gone, 0);
    all = await entries();
    expect(all.every((e) => e.presence == BookPresence.local), isTrue);
    expect(all.map((e) => e.book.id), contains(id));
  });

  test('a copy of a book is a duplicate, not a second book', () async {
    put('story.fb2', 'a.fb2');
    put('story.fb2', 'copy/a.fb2');
    final report = await indexer.scan(root);
    expect(report.found, 2);
    expect(report.added, 1);
    expect(report.duplicates, hasLength(1));
    expect(await entries(), hasLength(1));
    final again = await indexer.scan(root);
    expect(again.duplicates, hasLength(1));
    expect(again.added + again.moved, 0);
  });

  test('a corrupt file is an error and the rest still index', () async {
    put('corrupt.epub', 'bad.epub');
    put('story.fb2', 'good.fb2');
    put('password.pdf', 'locked.pdf');
    final report = await indexer.scan(root);
    expect(report.added, 1);
    expect(report.errors.map((e) => e.path.split(RegExp(r'[/\\]')).last), {
      'bad.epub',
      'locked.pdf',
    });
    expect(await entries(), hasLength(1));
  });

  test('scans of one root are serialised and events are reported', () async {
    put('story.fb2', 'a.fb2');
    put('comic.cbz', 'b.cbz');
    final events = <IndexEvent>[];
    final sub = indexer.events.listen(events.add);
    final reports = await Future.wait([indexer.scan(root), indexer.scan(root)]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await sub.cancel();
    expect(reports[0].added, 2);
    expect(reports[1].unchanged, 2);
    expect(events.whereType<ScanStarted>(), hasLength(2));
    expect(events.whereType<ScanFinished>(), hasLength(2));
    expect(events.whereType<ScanProgress>().last.total, 2);
  });

  test(
    'only as many engines as probe slots are started, and disposed',
    () async {
      for (var i = 0; i < 5; i++) {
        put(
          [
            'story.fb2',
            'comic.cbz',
            'scanned.pdf',
            'text-outline.pdf',
            'alice-in-wonderland.mobi',
          ][i],
          'b$i${['.fb2', '.cbz', '.pdf', '.pdf', '.mobi'][i]}',
        );
      }
      await indexer.scan(root);
      expect(log.started, lessThanOrEqualTo(2));
      expect(log.started, greaterThan(0));
      await indexer.dispose();
      expect(log.disposed, log.started);
    },
  );

  test('scanAll covers every root; a missing root is reported', () async {
    put('story.fb2', 'a.fb2');
    await db.library.addRoot(
      kind: RootKind.folder,
      path: '${tmp.path}/missing',
      displayName: 'Gone',
    );
    final reports = await indexer.scanAll();
    expect(reports, hasLength(2));
    expect(
      reports.expand((r) => r.errors).single.message,
      contains('not found'),
    );
    expect((await entries()), hasLength(1));
  });

  test('watch rescans after a change and unwatch stops it', () async {
    put('story.fb2', 'a.fb2');
    await indexer.scan(root);
    await indexer.watch(root);
    await indexer.watch(root); // idempotent
    final done = indexer.events.where((e) => e is ScanFinished).first;
    put('comic.cbz', 'b.cbz');
    await done.timeout(const Duration(seconds: 20));
    expect(await entries(), hasLength(2));
    await indexer.unwatch(root.id);
  });
}
