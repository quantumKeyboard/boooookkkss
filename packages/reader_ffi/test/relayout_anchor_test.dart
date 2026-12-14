// T508 / F-ANN-02 at the engine: a text range (chapter, offsets) stays on the same text in every layout. For each
// book, ranges are taken from the chapter text; in each layout (font size × margins × theme CSS, the same shape as
// design_system's toUserCss) the glyphs of the range's pages must spell exactly that text.
@Timeout(Duration(minutes: 15))
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';

import 'support/host_libreader.dart';

/// A reader layout like the app's: design_system's toUserCss shape for [theme] at [sizePt] with [marginPt].
LayoutParams _layout(double sizePt, double marginPt, String theme) {
  final (bg, fg) = theme == 'paper'
      ? ('#FAF0E4', '#1C1A17')
      : ('#141312', '#E6DFD3');
  return LayoutParams(
    pageWidthPt: 400,
    pageHeightPt: 600,
    fontSizePt: sizePt,
    userCss:
        '''
@page { margin: 16pt 0 !important; }
html { background-color: $bg !important; }
body {
  background-color: $bg !important;
  color: $fg !important;
  font-family: "Literata", serif !important;
  font-size: ${sizePt}pt !important;
  line-height: 1.6 !important;
  margin: 0 ${marginPt}pt !important;
  padding: 0 !important;
}
body * { color: $fg !important; background-color: transparent !important; }
p { text-indent: 1.2em !important; margin-top: 0 !important; margin-bottom: 0 !important; }
''',
  );
}

const _layouts = [
  (12.0, 16.0, 'ink'),
  (18.0, 44.0, 'paper'),
  (26.0, 16.0, 'paper'),
  (26.0, 44.0, 'ink'),
];

/// First page of [chapter] and the page after its last.
Future<(int, int)> _chapterPages(BookDocument doc, int chapter) async {
  final first = await doc.locationToPage(
    Location(chapter: chapter, pageInChapter: 0),
  );
  final next = chapter + 1 < doc.info.chapterCount
      ? await doc.locationToPage(
          Location(chapter: chapter + 1, pageInChapter: 0),
        )
      : doc.info.pageCount;
  return (first, next);
}

/// The page of [chapter] whose glyphs include [offset] (binary search on each page's first offset).
Future<int> _pageOf(BookDocument doc, int chapter, int offset) async {
  var (lo, hi) = await _chapterPages(doc, chapter);
  hi--;
  Future<int?> firstOffset(int page) async {
    final glyphs = (await doc.pageText(page)).glyphs;
    for (final g in glyphs) {
      if (g.chapter == chapter) return g.offset;
    }
    return null;
  }

  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    final f = await firstOffset(mid);
    if (f == null || f <= offset) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo;
}

/// The text the glyphs of [chapter] spell between [start] and [end], from the pages of the current layout.
Future<String> _spell(BookDocument doc, int chapter, int start, int end) async {
  final units = <int>[];
  final (_, next) = await _chapterPages(doc, chapter);
  for (
    var page = await _pageOf(doc, chapter, start);
    page < next && units.length < end - start;
    page++
  ) {
    for (final g in (await doc.pageText(page)).glyphs) {
      if (g.chapter == chapter && g.offset >= start && g.offset < end) {
        units.add(g.codeUnit);
      }
    }
  }
  return String.fromCharCodes(units);
}

void main() {
  late ReaderEngine engine;

  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    engine = await ReaderEngine.start(workerThreads: 1);
  });

  tearDownAll(() => engine.dispose());

  for (final (name, chapter) in [
    ('pride-and-prejudice.epub', 8),
    ('one-chapter.epub', 0),
    ('text-outline.pdf', 1),
  ]) {
    test('$name: ranges spell their quote in every layout', () async {
      final doc = await engine.open('${fixturesDir.path}/$name');
      addTearDown(doc.close);
      await doc.layout(_layout(16, 28, 'ink'));
      final len = await doc.chapterLength(chapter);
      expect(len, greaterThan(100));
      final ranges = [
        for (final at in [0.1, 0.5, 0.9])
          ((len * at).round(), ((len * at).round() + 60).clamp(0, len)),
      ];
      final quotes = [
        for (final (s, e) in ranges) await doc.chapterTextRange(chapter, s, e),
      ];
      for (final (size, margin, theme) in _layouts) {
        await doc.layout(_layout(size, margin, theme));
        for (var i = 0; i < ranges.length; i++) {
          final (s, e) = ranges[i];
          expect(
            await _spell(doc, chapter, s, e),
            quotes[i],
            reason: '$name @ $size pt, margin $margin, $theme: [$s, $e)',
          );
        }
      }
      // The quotes themselves do not depend on the layout.
      for (var i = 0; i < ranges.length; i++) {
        final (s, e) = ranges[i];
        expect(await doc.chapterTextRange(chapter, s, e), quotes[i]);
      }
    });
  }
}
