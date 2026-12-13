import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// DESIGN §6.4 rows: theme name → (background, text), read from the FINAL doc.
Map<String, (Color, Color)> designDocThemes() {
  final doc = File('../../docs/DESIGN.md').readAsStringSync();
  final row = RegExp(
    r'^\| \**(\w+)\**(?: \(default\))? \| `#([0-9A-Fa-f]{6})` \| `#([0-9A-Fa-f]{6})` \|',
    multiLine: true,
  );
  Color c(String h) => Color(0xFF000000 | int.parse(h, radix: 16));
  return {
    for (final m in row.allMatches(doc))
      if (m[1] != 'ink' && m[1] != 'surface') m[1]!: (c(m[2]!), c(m[3]!)),
  };
}

Color hex(int rgb) => Color(0xFF000000 | rgb);

void main() {
  group('six reader themes (DESIGN §6.4 + VISUAL_SPEC §4)', () {
    test('there are six, in order, Ink first and default', () {
      expect(ReaderThemes.all.map((t) => t.name), [
        'Ink',
        'OLED',
        'Paper',
        'Sepia',
        'Dusk',
        'Moss',
      ]);
      expect(ReaderThemes.defaultTheme, ReaderThemes.ink);
    });

    test('background and text equal the DESIGN §6.4 table', () {
      final doc = designDocThemes();
      expect(doc.keys, ['Ink', 'OLED', 'Paper', 'Sepia', 'Dusk', 'Moss']);
      for (final t in ReaderThemes.all) {
        expect(t.background, doc[t.name]!.$1, reason: '${t.name} background');
        expect(t.text, doc[t.name]!.$2, reason: '${t.name} text');
      }
    });

    test('header band, surface, accent and darkness follow VISUAL_SPEC §4', () {
      // (theme, header band, surface, accent, isDark)
      final spec = <(ReaderTheme, int, int, int, bool)>[
        (ReaderThemes.ink, 0x0E0D0C, 0x1E1D1B, 0x14B8A6, true),
        (ReaderThemes.oled, 0x000000, 0x121212, 0x14B8A6, true),
        (ReaderThemes.paper, 0xEFE2D1, 0xF3E7D8, 0x0F766E, false),
        (ReaderThemes.sepia, 0xE7D6B6, 0xEBDBBE, 0x0F766E, false),
        (ReaderThemes.dusk, 0x171A1F, 0x272C34, 0x14B8A6, true),
        (ReaderThemes.moss, 0x121814, 0x202A23, 0x14B8A6, true),
      ];
      for (final (t, header, surface, accent, dark) in spec) {
        expect(t.headerBand, hex(header), reason: '${t.name} headerBand');
        expect(t.surface, hex(surface), reason: '${t.name} surface');
        expect(t.accent, hex(accent), reason: '${t.name} accent');
        expect(t.isDark, dark, reason: '${t.name} isDark');
      }
      expect(ReaderThemes.oled.headerRule, hex(0x1C1C1C));
      expect(ReaderThemes.ink.headerRule, isNull);
    });

    test('ids are unique; byId falls back to Ink', () {
      expect(ReaderThemes.all.map((t) => t.id).toSet().length, 6);
      expect(ReaderThemes.byId('paper'), ReaderThemes.paper);
      expect(ReaderThemes.byId('nope'), ReaderThemes.ink);
    });

    test('Paper is the default light theme, Ink the default dark', () {
      expect(ReaderThemes.defaultLight, ReaderThemes.paper);
      expect(ReaderThemes.defaultDark, ReaderThemes.ink);
      expect(ReaderThemes.defaultLight.isDark, isFalse);
      expect(ReaderThemes.defaultDark.isDark, isTrue);
    });

    test('engine background is 0xRRGGBBAA, opaque', () {
      expect(ReaderThemes.paper.engineBackgroundRgba, 0xFAF0E4FF);
      expect(ReaderThemes.ink.engineBackgroundRgba, 0x141312FF);
      expect(ReaderThemes.oled.engineBackgroundRgba, 0x000000FF);
    });

    test('dim is the text colour at 45 %', () {
      expect(ReaderThemes.ink.dim.a, closeTo(0.45, 0.005));
      expect(
        ReaderThemes.ink.dim.toARGB32() & 0xFFFFFF,
        ReaderThemes.ink.text.toARGB32() & 0xFFFFFF,
      );
    });
  });

  group('ReaderTypography defaults (INSPIRATIONS)', () {
    test('Literata 20, line height 1.6, indent 1.5 em, margins 28', () {
      const t = ReaderTypography();
      expect(t.font, ReaderFonts.literata);
      expect(t.sizePt, 20);
      expect(t.lineHeight, 1.6);
      expect(t.firstLineIndentEm, 1.5);
      expect(t.marginPt, 28);
    });
    test('copyWith changes only what is asked', () {
      final t = const ReaderTypography().copyWith(
        sizePt: 24,
        font: ReaderFonts.lora,
      );
      expect(t.sizePt, 24);
      expect(t.font, ReaderFonts.lora);
      expect(t.lineHeight, 1.6);
    });
  });

  group('toUserCss', () {
    const typography = ReaderTypography();

    test(
      'applies font family, size, line height, margins, indent and colours',
      () {
        final css = toUserCss(ReaderThemes.paper, typography);
        expect(css, contains('font-family: "Literata", serif'));
        expect(css, contains('font-size: 20pt'));
        expect(css, contains('line-height: 1.6'));
        expect(css, contains('margin: 0 28pt'));
        expect(css, contains('text-indent: 1.5em'));
        expect(css, contains('color: #1C1A17')); // Paper text
        expect(css, contains('background-color: #FAF0E4')); // Paper background
      },
    );

    test('a changed typography is reflected', () {
      final css = toUserCss(
        ReaderThemes.ink,
        const ReaderTypography(
          font: ReaderFonts.raleway,
          sizePt: 17.5,
          lineHeight: 1.9,
          marginPt: 16,
          firstLineIndentEm: 0,
        ),
      );
      expect(css, contains('font-family: "Raleway", sans-serif'));
      expect(css, contains('font-size: 17.5pt'));
      expect(css, contains('line-height: 1.9'));
      expect(css, contains('margin: 0 16pt'));
      expect(css, contains('text-indent: 0em'));
      expect(css, contains('color: #E6DFD3'));
    });

    test('every font has a generic fallback of the right kind', () {
      for (final f in ReaderFonts.all) {
        final css = toUserCss(ReaderThemes.ink, ReaderTypography(font: f));
        expect(
          css,
          contains(
            'font-family: "${f.family}", ${f.isSerif ? 'serif' : 'sans-serif'}',
          ),
          reason: f.id,
        );
      }
    });

    test('NEVER changes what is drawn: no display, generated content, text-transform, visibility', () {
      // libreader's page text (T108) breaks if the CSS adds, removes or recases text.
      final forbidden = RegExp(
        r'display\s*:|content\s*:|text-transform\s*:|::?before|::?after|visibility\s*:|font-variant|@import|url\(',
        caseSensitive: false,
      );
      for (final theme in ReaderThemes.all) {
        for (final font in ReaderFonts.all) {
          final css = toUserCss(theme, ReaderTypography(font: font));
          expect(
            forbidden.hasMatch(css),
            isFalse,
            reason: '${theme.id}/${font.id}:\n$css',
          );
        }
      }
    });

    test('colours are emitted as #RRGGBB for all six themes', () {
      for (final t in ReaderThemes.all) {
        final css = toUserCss(t, typography);
        String h(Color c) =>
            '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
        expect(css, contains(h(t.text)), reason: t.id);
        expect(css, contains(h(t.background)), reason: t.id);
      }
    });
  });
}
