// Page text and chapter text against libreader's test build, whose live counters catch leaked text
// buffers. Builds it on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';

import 'support/host_libreader.dart';
import 'support/native_counts.dart';

const _none = (pixelBuffers: 0, jobs: 0, docs: 0, textBuffers: 0);

Matcher _readerError(ReaderError e) =>
    throwsA(isA<ReaderException>().having((x) => x.error, 'error', e));

LayoutParams _layout(double font) =>
    LayoutParams(pageWidthPt: 400, pageHeightPt: 600, fontSizePt: font);

/// The chapter's text spelled from the glyphs of its pages in the current layout. Checks that every
/// glyph belongs to the chapter and that offsets run 0, 1, 2, ...
Future<String> _spellChapter(BookDocument doc, int chapter) async {
  final units = <int>[];
  for (
    var page = await doc.locationToPage(
      Location(chapter: chapter, pageInChapter: 0),
    );
    page < doc.info.pageCount;
    page++
  ) {
    if ((await doc.pageToLocation(page)).chapter != chapter) break;
    for (final g in (await doc.pageText(page)).glyphs) {
      expect((g.chapter, g.offset), (chapter, units.length));
      units.add(g.codeUnit);
    }
  }
  return String.fromCharCodes(units);
}

Future<String> _chapterText(BookDocument doc, int chapter) async =>
    doc.chapterTextRange(chapter, 0, await doc.chapterLength(chapter));

void main() {
  late ReaderEngine engine;
  late NativeCounter counts;

  Future<BookDocument> open(String name) async {
    final doc = await engine.open('${fixturesDir.path}/$name');
    addTearDown(doc.close);
    return doc;
  }

  setUpAll(() async {
    final dll = await buildHostLibreader(counting: true);
    debugLibreaderPath = dll;
    counts = NativeCounter(dll);
    engine = await ReaderEngine.start(workerThreads: 1);
  });

  tearDownAll(() => engine.dispose());

  // Every test leaves libreader holding nothing: every page text and string was freed.
  tearDown(() async => expect(await counts.settle(_none), _none));

  test(
    'a PDF page: glyphs spell the page text, with boxes on the page',
    () async {
      final doc = await open('text-outline.pdf');
      final text = await doc.pageText(0);
      expect(text.glyphs, isNotEmpty);
      expect(await _spellChapter(doc, 0), await _chapterText(doc, 0));
      final size = await doc.pageSize(0);
      for (final g in text.glyphs) {
        expect(g.box.left, inInclusiveRange(-1, size.width + 1));
        expect(g.box.top, inInclusiveRange(-1, size.height + 1));
        expect(g.box.width, greaterThanOrEqualTo(0));
      }
      final drawn = text.glyphs.where((g) => g.box.width > 0);
      expect(drawn.every((g) => g.codeUnit > 0x20), isTrue);
    },
  );

  test('an image-only page has no glyphs but its image blocks', () async {
    final doc = await open('scanned.pdf');
    final text = await doc.pageText(0);
    expect(text.glyphs, isEmpty);
    expect(text.imageBlocks, isNotEmpty);
    expect(text.imageBlocks.first.width, greaterThan(0));
    expect(await doc.chapterLength(0), 0);
  });

  test('EPUB chapter text from pages is the same at 12 pt and 22 pt', () async {
    final doc = await open('alice-in-wonderland.epub');
    final pages = <int>[];
    final spelled = <List<String>>[];
    for (final font in [12.0, 22.0]) {
      pages.add(await doc.layout(_layout(font)));
      spelled.add([for (var c = 1; c <= 3; c++) await _spellChapter(doc, c)]);
    }
    expect(pages[1], greaterThan(pages[0]));
    for (var c = 1; c <= 3; c++) {
      final text = await _chapterText(doc, c);
      expect(text.length, greaterThan(1000));
      expect(spelled[0][c - 1], text, reason: 'chapter $c at 12 pt');
      expect(spelled[1][c - 1], text, reason: 'chapter $c at 22 pt');
    }
  });

  test('chapterTextRange returns the UTF-16 range', () async {
    final doc = await open('alice-in-wonderland.epub');
    await doc.layout(_layout(16));
    final whole = await _chapterText(doc, 1);
    expect(await doc.chapterTextRange(1, 10, 40), whole.substring(10, 40));
    expect(await doc.chapterTextRange(1, 5, 5), '');
  });

  test('bad pages, chapters and ranges throw ReaderException(range)', () async {
    final doc = await open('text-outline.pdf');
    final len = await doc.chapterLength(0);
    await expectLater(doc.pageText(-1), _readerError(ReaderError.range));
    await expectLater(
      doc.pageText(doc.info.pageCount),
      _readerError(ReaderError.range),
    );
    await expectLater(
      doc.chapterLength(doc.info.chapterCount),
      _readerError(ReaderError.range),
    );
    await expectLater(
      doc.chapterTextRange(0, 2, 1),
      _readerError(ReaderError.range),
    );
    await expectLater(
      doc.chapterTextRange(0, 0, len + 1),
      _readerError(ReaderError.range),
    );
  });

  test('text calls throw StateError synchronously once closed', () async {
    final doc = await open('text-outline.pdf');
    await doc.close();
    expect(() => doc.pageText(0), throwsStateError);
    expect(() => doc.chapterLength(0), throwsStateError);
    expect(() => doc.chapterTextRange(0, 0, 1), throwsStateError);
  });
}
