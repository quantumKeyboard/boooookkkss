// ReaderEngine.registerFont (proposal 302): a registered reader font changes reflowable layout, never its text.
@Timeout(Duration(minutes: 15))
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';

import 'support/host_libreader.dart';

final _fonts = '${repoRoot.path}/packages/design_system/assets/fonts';
const _book = 'pride-and-prejudice.epub';

/// Glyph widths and (code unit, offset) pairs of the first 300 glyphs of chapter 1, on a page tall enough to
/// hold the same text in any font.
Future<(double, List<(int, int)>)> _chapterOne(
  ReaderEngine engine,
  String css,
) async {
  final doc = await engine.open('${fixturesDir.path}/$_book');
  try {
    await doc.layout(
      LayoutParams(
        pageWidthPt: 400,
        pageHeightPt: 100000,
        fontSizePt: 12,
        userCss: css,
      ),
    );
    final page = await doc.locationToPage(
      const Location(chapter: 1, pageInChapter: 0),
    );
    final glyphs = (await doc.pageText(page)).glyphs.take(300).toList();
    expect(glyphs, hasLength(300));
    final width = glyphs.fold(0.0, (w, g) => w + g.box.right - g.box.left);
    return (width, [for (final g in glyphs) (g.codeUnit, g.offset)]);
  } finally {
    await doc.close();
  }
}

void main() {
  late ReaderEngine engine;

  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    engine = await ReaderEngine.start(workerThreads: 1);
  });

  tearDownAll(() => engine.dispose());

  test('a registered font changes the layout but not the text', () async {
    const css = 'body { font-family: "Raleway", sans-serif !important; }';
    final (before, textBefore) = await _chapterOne(engine, css);
    await engine.registerFont(family: 'Raleway', path: '$_fonts/Raleway.ttf');
    final (after, textAfter) = await _chapterOne(engine, css);
    expect((after - before).abs(), greaterThan(before * 0.01));
    expect(textAfter, textBefore);
  });

  test('an unreadable font fails with ReaderError.open', () async {
    await expectLater(
      engine.registerFont(family: 'Nope', path: '$_fonts/missing.ttf'),
      throwsA(
        isA<ReaderException>().having(
          (e) => e.error,
          'error',
          ReaderError.open,
        ),
      ),
    );
  });

  test('bad arguments fail with ReaderError.argument', () async {
    await expectLater(
      engine.registerFont(family: '', path: '$_fonts/Lora.ttf'),
      throwsA(
        isA<ReaderException>().having(
          (e) => e.error,
          'error',
          ReaderError.argument,
        ),
      ),
    );
  });
}
