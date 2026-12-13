import 'package:design_system/design_system.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void expectRole(
  TextStyle s, {
  required String family,
  required double size,
  required double line,
  required int weight,
  double tracking = 0,
}) {
  expect(s.fontFamily, 'packages/design_system/$family');
  expect(s.fontSize, size);
  expect(s.height! * s.fontSize!, closeTo(line, 0.001));
  expect(s.fontWeight, FontWeight.values[weight ~/ 100 - 1]);
  expect(s.fontVariations, contains(FontVariation('wght', weight.toDouble())));
  expect(s.letterSpacing ?? 0, tracking);
}

void main() {
  group('type roles match VISUAL_SPEC §2.2', () {
    test('Oswald roles', () {
      expectRole(
        BkText.displayXL,
        family: 'Oswald',
        size: 40,
        line: 44,
        weight: 600,
      );
      expectRole(
        BkText.display,
        family: 'Oswald',
        size: 28,
        line: 32,
        weight: 600,
      );
      expectRole(
        BkText.statNumber,
        family: 'Oswald',
        size: 40,
        line: 44,
        weight: 700,
      );
      expectRole(
        BkText.pillTitle,
        family: 'Oswald',
        size: 16,
        line: 20,
        weight: 500,
        tracking: 0.4,
      );
      expectRole(
        BkText.wordmark,
        family: 'Oswald',
        size: 20,
        line: 24,
        weight: 600,
        tracking: 0.4,
      );
      expect(
        BkText.statNumber.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });
    test('Cormorant Garamond roles', () {
      expectRole(
        BkText.sectionCaps,
        family: 'CormorantGaramond',
        size: 16,
        line: 20,
        weight: 700,
        tracking: 2.0,
      );
      expectRole(
        BkText.vaultWord,
        family: 'CormorantGaramond',
        size: 28,
        line: 32,
        weight: 600,
      );
    });
    test('Manrope roles', () {
      expectRole(
        BkText.title,
        family: 'Manrope',
        size: 17,
        line: 24,
        weight: 700,
      );
      expectRole(
        BkText.body,
        family: 'Manrope',
        size: 15,
        line: 22,
        weight: 500,
      );
      expectRole(
        BkText.bodySmall,
        family: 'Manrope',
        size: 13,
        line: 18,
        weight: 500,
      );
      expectRole(
        BkText.label,
        family: 'Manrope',
        size: 12,
        line: 16,
        weight: 600,
      );
      expectRole(
        BkText.overline,
        family: 'Manrope',
        size: 11,
        line: 14,
        weight: 700,
        tracking: 0.8,
      );
    });
    test('roles carry no colour (components choose it)', () {
      for (final s in BkText.all) {
        expect(s.color, isNull);
      }
    });
  });

  group('reader fonts (DESIGN §6.2)', () {
    test('the six reader fonts, in order', () {
      expect(ReaderFonts.all.map((f) => f.label), [
        'Andada Pro',
        'Lora',
        'Literata',
        'Manrope',
        'Raleway',
        'OpenDyslexic',
      ]);
    });
    test('ids are unique and look up', () {
      final ids = ReaderFonts.all.map((f) => f.id).toSet();
      expect(ids.length, ReaderFonts.all.length);
      expect(ReaderFonts.byId('literata').label, 'Literata');
      expect(ReaderFonts.byId('nope'), ReaderFonts.literata);
    });
    test('a reader font builds a TextStyle with the asked metrics', () {
      final s = ReaderFonts.literata.style(size: 20, lineHeight: 1.6);
      expect(s.fontFamily, 'packages/design_system/Literata');
      expect(s.fontSize, 20);
      expect(s.height, 1.6);
    });
    test('the default reader font is Literata (INSPIRATIONS)', () {
      expect(ReaderFonts.defaultFont, ReaderFonts.literata);
    });
  });
}
