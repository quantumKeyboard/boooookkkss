import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

double widthOf(String family, {FontWeight weight = FontWeight.w400}) {
  final tp = TextPainter(
    text: TextSpan(
      text: 'Hamburgefonstiv 0123456789',
      style: TextStyle(
        fontFamily: 'packages/design_system/$family',
        fontSize: 40,
        fontWeight: weight,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return tp.width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadDesignSystemFonts);

  test('every bundled family loads and is not the test fallback (Ahem)', () {
    // Ahem renders every glyph as a 1 em square: width = chars * size.
    final ahem = 'Hamburgefonstiv 0123456789'.length * 40.0;
    for (final family in BkFonts.all) {
      expect(widthOf(family), isNot(closeTo(ahem, 0.5)), reason: family);
    }
  });

  test('the families are distinct typefaces', () {
    final widths = {for (final f in BkFonts.all) f: widthOf(f)};
    expect(widths.values.toSet().length, widths.length, reason: '$widths');
  });

  test('variable fonts respond to the weight axis', () {
    // Wider strokes → wider advance for Oswald / Manrope when wght goes 400 → 700.
    for (final f in [BkFonts.oswald, BkFonts.manrope]) {
      final regular = widthOf(f);
      final bold = TextPainter(
        text: TextSpan(
          text: 'Hamburgefonstiv 0123456789',
          style: TextStyle(
            fontFamily: 'packages/design_system/$f',
            fontSize: 40,
            fontVariations: const [FontVariation.weight(700)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      expect(bold.width, greaterThan(regular), reason: f);
    }
  });

  test('every family ships its OFL licence and is listed in SOURCES.md', () {
    final dir = Directory('assets/fonts/licenses');
    final names = dir.listSync().map((e) => e.uri.pathSegments.last).toSet();
    for (final f in [
      'oswald',
      'cormorantgaramond',
      'manrope',
      'andadapro',
      'lora',
      'literata',
      'raleway',
      'opendyslexic',
    ]) {
      expect(names, contains('OFL-$f.txt'));
    }
    final sources = File('assets/fonts/SOURCES.md').readAsStringSync();
    for (final file
        in Directory('assets/fonts')
            .listSync()
            .whereType<File>()
            .map((e) => e.uri.pathSegments.last)
            .where((n) => n.endsWith('.ttf') || n.endsWith('.otf'))) {
      expect(sources, contains(file), reason: 'SOURCES.md lacks $file');
    }
  });
}
