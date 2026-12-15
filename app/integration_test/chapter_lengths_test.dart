// T707: the chapter-lengths scan on real books (docs/modules/stats.md): the table is complete, equals what the reader
// sees through `chapterLength`, and is the same after the book is laid out at another size.
// Run: `flutter test integration_test/chapter_lengths_test.dart -d windows` (or `-d emulator-5554`).
import 'dart:io';

import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'support/books.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final epub in [true, false]) {
    testWidgets('scan of the ${epub ? 'EPUB' : 'PDF'} is layout independent', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final dir = Directory.systemTemp.createTempSync('bk_cl_');
        final path = testBook(dir, epub: epub);
        final engine = await ReaderEngine.start();
        final db = AppDatabase.inMemory();
        final book = await db.books.ensureOpened(
          partialHash: 'h$epub',
          format: epub ? BookFormat.epub : BookFormat.pdf,
          localPath: path,
          sizeBytes: 1,
        );
        final scanner = ChapterLengthsScanner(
          engine: engine,
          repo: db.chapterLengths,
          startDelay: Duration.zero,
          pause: Duration.zero,
        );
        final watch = Stopwatch()..start();
        expect(
          await scanner.scan(
            bookId: book.id,
            path: path,
            cancelled: () => false,
          ),
          isTrue,
        );
        report(
          'scan ${epub ? 'epub' : 'pdf'}: ${watch.elapsedMilliseconds} ms',
        );
        final table = (await db.chapterLengths.get(book.id))!;
        expect(table.complete, isTrue);
        expect(table.lengths.total, greaterThan(0));

        final doc = await engine.open(path);
        for (final size in [12.0, 22.0]) {
          await doc.layout(
            LayoutParams(pageWidthPt: 320, pageHeightPt: 520, fontSizePt: size),
          );
          expect(doc.info.chapterCount, table.lengths.chapterCount);
          for (var c = 0; c < doc.info.chapterCount; c += 1 + c ~/ 8) {
            expect(await doc.chapterLength(c), table.lengths.lengths[c]);
          }
        }
        final first = table.lengths.lengths.indexWhere((l) => l > 40);
        if (first >= 0) {
          expect((await doc.chapterTextRange(first, 0, 40)).length, 40);
        }
        await doc.close();
        await db.close();
        await engine.dispose();
      });
    });
  }

  testWidgets('scan time of a 400-page PDF', (tester) async {
    await tester.runAsync(() async {
      final dir = Directory.systemTemp.createTempSync('bk_cl_big_');
      final path = '${dir.path}/big.pdf';
      File(path).writeAsStringSync(generatedLongPdf(pages: 400));
      final engine = await ReaderEngine.start();
      final db = AppDatabase.inMemory();
      final book = await db.books.ensureOpened(
        partialHash: 'big',
        format: BookFormat.pdf,
        localPath: path,
        sizeBytes: 1,
      );
      final watch = Stopwatch()..start();
      expect(
        await ChapterLengthsScanner(
          engine: engine,
          repo: db.chapterLengths,
          startDelay: Duration.zero,
        ).scan(bookId: book.id, path: path, cancelled: () => false),
        isTrue,
      );
      report('scan 400-page pdf: ${watch.elapsedMilliseconds} ms');
      final table = (await db.chapterLengths.get(book.id))!;
      expect(table.lengths.chapterCount, 400);
      expect(table.lengths.total, greaterThan(400 * 1000));
      await db.close();
      await engine.dispose();
    });
  });
}
