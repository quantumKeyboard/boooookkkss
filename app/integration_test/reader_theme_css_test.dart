// T203: reader themes reach the pixels. Lays out a fixture EPUB through reader_ffi + libreader with the
// design system's user CSS and checks the rendered page: background colour, text colour, margins.
// Run: `flutter test integration_test/reader_theme_css_test.dart -d windows`.
import 'dart:ui' as ui;

import 'package:boooookkkss/dev/engine_probe.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'support/harness.dart' show relaxRootFfiBudget;

const _pageW = 400, _pageH = 600;

/// A rendered page as RGBA bytes.
class _Page {
  _Page(this.rgba);
  final List<int> rgba;

  (int, int, int) at(int x, int y) {
    final i = (y * _pageW + x) * 4;
    return (rgba[i], rgba[i + 1], rgba[i + 2]);
  }
}

(int, int, int) _rgb(ui.Color c) {
  final v = c.toARGB32();
  return ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF);
}

int _dist((int, int, int) a, (int, int, int) b) =>
    (a.$1 - b.$1).abs() + (a.$2 - b.$2).abs() + (a.$3 - b.$3).abs();

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  late ReaderEngine engine;
  late String epub;

  setUpAll(() async {
    engine = await ReaderEngine.start();
    final paths = await locateProbeFixtures(searchRepo: true);
    epub = paths.firstWhere((p) => p.endsWith('alice-in-wonderland.epub'));
  });
  tearDownAll(() => engine.dispose());

  /// Opens the EPUB, lays it out with [css], renders a body-text page on [background].
  Future<_Page> render({String? css, required int background}) async {
    final doc = await engine.open(epub);
    addTearDown(doc.close);
    final pages = await doc.layout(
      LayoutParams(
        pageWidthPt: _pageW.toDouble(),
        pageHeightPt: _pageH.toDouble(),
        fontSizePt: 20,
        userCss: css,
      ),
    );
    expect(pages, greaterThan(10));
    final image = await doc
        .renderTile(
          TileRequest(
            page: 12,
            scale: 1,
            x: 0,
            y: 0,
            w: _pageW,
            h: _pageH,
            invertText: false,
            backgroundRgba: background,
          ),
        )
        .image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return _Page(data!.buffer.asUint8List());
  }

  /// Leftmost and rightmost x of any pixel that is not [bg], and the pixel furthest from [bg].
  ({int left, int right, (int, int, int) strongest}) inkExtent(
    _Page p,
    (int, int, int) bg,
  ) {
    var left = _pageW, right = -1;
    var strongest = bg, best = 0;
    for (var y = 0; y < _pageH; y++) {
      for (var x = 0; x < _pageW; x++) {
        final px = p.at(x, y);
        final d = _dist(px, bg);
        if (d > 24) {
          if (x < left) left = x;
          if (x > right) right = x;
        }
        if (d > best) {
          best = d;
          strongest = px;
        }
      }
    }
    return (left: left, right: right, strongest: strongest);
  }

  for (final theme in [ReaderThemes.ink, ReaderThemes.paper]) {
    testWidgets(
      '${theme.name}: background, text colour and margins reach the page',
      (_) async {
        final css = toUserCss(theme, const ReaderTypography());
        final page = await render(
          css: css,
          background: theme.engineBackgroundRgba,
        );
        final bg = _rgb(theme.background);

        expect(
          page.at(2, 2),
          bg,
          reason: 'top-left corner is the theme background',
        );
        expect(
          page.at(_pageW - 3, _pageH - 3),
          bg,
          reason: 'bottom-right corner too',
        );

        final ink = inkExtent(page, bg);
        expect(ink.right, greaterThan(0), reason: 'the page has text');
        expect(
          _dist(ink.strongest, _rgb(theme.text)),
          lessThan(24),
          reason:
              'the darkest/brightest text pixel is the theme text colour, got ${ink.strongest}',
        );
        // 28 pt margins (the first-line indent only moves ink further in).
        expect(ink.left, greaterThanOrEqualTo(26));
        expect(ink.right, lessThanOrEqualTo(_pageW - 26));
      },
    );
  }

  testWidgets(
    'without CSS the text is the engine default, so the CSS is what changes it',
    (_) async {
      final theme = ReaderThemes.ink;
      final plain = await render(
        css: null,
        background: theme.engineBackgroundRgba,
      );
      final themed = await render(
        css: toUserCss(theme, const ReaderTypography()),
        background: theme.engineBackgroundRgba,
      );
      final bg = _rgb(theme.background);
      expect(
        _dist(inkExtent(plain, bg).strongest, _rgb(theme.text)),
        greaterThan(60),
      );
      expect(
        _dist(inkExtent(themed, bg).strongest, _rgb(theme.text)),
        lessThan(24),
      );
    },
  );

  testWidgets(
    'theme CSS never changes what is drawn: the pages still spell the chapter text (T108)',
    (_) async {
      /// The chapter of [page] as the glyphs of its pages spell it, and as libreader's chapter text has it.
      Future<(String, String)> spelled(String? css) async {
        final doc = await engine.open(epub);
        addTearDown(doc.close);
        final pages = await doc.layout(
          LayoutParams(
            pageWidthPt: _pageW.toDouble(),
            pageHeightPt: _pageH.toDouble(),
            fontSizePt: 20,
            userCss: css,
          ),
        );
        final chapter = (await doc.pageToLocation(12)).chapter;
        final units = <int>[];
        for (var page = 0; page < pages; page++) {
          if ((await doc.pageToLocation(page)).chapter != chapter) continue;
          for (final g in (await doc.pageText(page)).glyphs) {
            expect(
              (g.chapter, g.offset),
              (chapter, units.length),
              reason: 'glyph offsets run 0, 1, 2, … in page order',
            );
            units.add(g.codeUnit);
          }
        }
        final whole = await doc.chapterTextRange(
          chapter,
          0,
          await doc.chapterLength(chapter),
        );
        return (String.fromCharCodes(units), whole);
      }

      final (plainDrawn, plainWhole) = await spelled(null);
      expect(plainWhole, isNotEmpty);
      expect(plainDrawn, plainWhole);
      for (final theme in ReaderThemes.all) {
        final (drawn, whole) = await spelled(
          toUserCss(theme, const ReaderTypography()),
        );
        expect(
          whole,
          plainWhole,
          reason: '${theme.id}: chapter text is layout-independent',
        );
        expect(
          drawn,
          whole,
          reason: '${theme.id}: what is drawn is exactly the chapter text',
        );
      }
    },
  );
}
