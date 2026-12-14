// ADR 0009's open check: a chapter's cropped page heights add up to its tall-page content height, within
// a small difference per page join. Measured on P&P chapter 11 (a generated chapter on Android).
// Run: `flutter test integration_test/page_geometry_test.dart -d windows`.
import 'dart:io';

import 'package:boooookkkss/features/reader/page_geometry.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'support/books.dart';
import 'support/harness.dart' show relaxRootFfiBudget;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  late ReaderEngine engine;
  late AppDatabase db;
  setUpAll(() async {
    engine = await ReaderEngine.start();
    db = AppDatabase.inMemory();
  });
  tearDownAll(() async {
    await db.close();
    await engine.dispose();
  });

  Future<ChapterPages> measure(
    BookDocument doc,
    String bookId,
    int chapter,
    double w,
    double h,
    double font,
  ) async {
    final pages = await doc.layout(
      LayoutParams(pageWidthPt: w, pageHeightPt: h, fontSizePt: font),
    );
    return DocPageGeometry(
      doc: doc,
      bookId: bookId,
      signature: '$w×$h@$font',
      pageCount: pages,
      cache: db.layoutCache,
    ).chapter(chapter);
  }

  for (final (name, w, h, font) in [
    ('phone', 400.0, 700.0, 12.0),
    ('desktop', 700.0, 900.0, 14.0),
  ]) {
    testWidgets('$name: cropped page heights add up to the content height', (
      tester,
    ) async {
      // P&P chapter 11 on the desktop; on Android (no fixtures on the device) a long generated chapter.
      final path = testBook(
        Directory.systemTemp.createTempSync('bk_geo_'),
        epub: true,
      );
      final chapter = isGenerated(path) ? 2 : 11;
      final bookId = (await db.books.ensureOpened(
        partialHash: '${path.hashCode}-$name',
        format: BookFormat.epub,
        localPath: path,
        sizeBytes: 1,
      )).id;
      final doc = await engine.open(path);
      addTearDown(doc.close);

      final tall = await measure(doc, bookId, chapter, w, 100000, font);
      final paged = await measure(doc, bookId, chapter, w, h, font);
      final textPages = paged.pages.where((p) => p.height > 0).length;
      final joins = textPages - 1;
      final gap = tall.contentHeight - paged.contentHeight;
      // ignore: avoid_print
      print(
        'ADR0009 $name ch$chapter: tall ${tall.contentHeight.toStringAsFixed(1)} pt '
        '(${tall.pages.length} p), paged ${paged.contentHeight.toStringAsFixed(1)} pt '
        '($textPages text pages), gap ${gap.toStringAsFixed(1)} pt = '
        '${(gap / joins).toStringAsFixed(1)} pt per join',
      );
      // Measured (T307): each join ADDS about 3 pt (glyph boxes, ascender to descender, are taller than the
      // line pitch, so a cut counts that overlap twice); nothing is lost or clipped. Allow up to one font size
      // per join either way.
      expect((gap / joins).abs(), lessThanOrEqualTo(font));
    });
  }
}
