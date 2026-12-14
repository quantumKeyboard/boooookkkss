// DESIGN §12: 1,000 books indexed in < 60 s on desktop (partial hash, background isolates).
// The library is generated here and deleted afterwards; nothing is committed.
@Timeout(Duration(minutes: 20))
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
import 'support/library_gen.dart';

void main() {
  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    debugRootFfiBudget = hostTestRootFfiBudget;
  });

  test('a generated book opens (sanity for the generator)', () async {
    final dir = Directory.systemTemp.createTempSync('bk_gen');
    addTearDown(() => dir.deleteSync(recursive: true));
    generateLibrary(dir, epubs: 2, pdfs: 2);
    final engine = await ReaderEngine.start(workerThreads: 2);
    addTearDown(engine.dispose);
    for (final f in dir.listSync(recursive: true).whereType<File>()) {
      final doc = await engine.open(f.path);
      expect(doc.info.title ?? 'pdf', isNotEmpty);
      final epub = f.path.endsWith('.epub');
      expect(doc.info.format, epub ? BookFormat.epub : BookFormat.pdf);
      if (epub) expect(doc.info.title, startsWith('Book '));
      expect(await doc.cover(maxW: 400, maxH: 600), isNotNull);
      await doc.close();
    }
  });

  test(
    '1,000 generated books index in under 60 s; a rescan in under 5 s',
    () async {
      final dir = Directory.systemTemp.createTempSync('bk_budget');
      addTearDown(() => dir.deleteSync(recursive: true));
      final lib = Directory('${dir.path}/library')..createSync();
      final made = Stopwatch()..start();
      final total = generateLibrary(lib);
      // ignore: avoid_print
      print('generated $total files in ${made.elapsedMilliseconds} ms');
      expect(total, 1000);

      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final indexer = await LibraryIndexer.start(
        library: db.library,
        coversDir: '${dir.path}/covers',
      );
      addTearDown(indexer.dispose);
      final root = await db.library.addRoot(
        kind: RootKind.folder,
        path: lib.path,
        displayName: 'Library',
      );

      final first = await indexer.scan(root);
      // ignore: avoid_print
      print('first scan: $first');
      expect(first.errors, isEmpty);
      expect(first.found, 1000);
      expect(first.added, 1000);
      expect(first.elapsed, lessThan(const Duration(seconds: 60)));

      final entries = await db.library.watchEntries().first;
      expect(entries, hasLength(1000));
      expect(entries.map((e) => e.book.id).toSet(), hasLength(1000));
      expect(entries.every((e) => e.book.coverPath != null), isTrue);
      expect(
        Directory('${dir.path}/covers').listSync().whereType<File>().length,
        1000,
      );
      expect((await db.library.watchShelves().first).length, greaterThan(20));

      final second = await indexer.scan(root);
      // ignore: avoid_print
      print('rescan: $second');
      expect(second.unchanged, 1000);
      expect(second.added + second.moved + second.updated + second.gone, 0);
      expect(second.elapsed, lessThan(const Duration(seconds: 5)));
    },
  );
}
