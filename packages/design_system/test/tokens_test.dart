import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// DESIGN §6.1 token name → value, read from the FINAL design doc itself so a drift in either place fails.
Map<String, Color> designDocColours() {
  final doc = File('../../docs/DESIGN.md').readAsStringSync();
  final row = RegExp(r'^\| `(\w+)` \| `#([0-9A-Fa-f]{6})` \|', multiLine: true);
  return {
    for (final m in row.allMatches(doc))
      m[1]!: Color(0xFF000000 | int.parse(m[2]!, radix: 16)),
  };
}

void main() {
  group('colours match DESIGN §6.1 exactly', () {
    final expected = designDocColours();
    final actual = <String, Color>{
      'ink': BkColors.ink,
      'surface': BkColors.surface,
      'surface2': BkColors.surface2,
      'line': BkColors.line,
      'teal': BkColors.teal,
      'tealLight': BkColors.tealLight,
      'tealDeep': BkColors.tealDeep,
      'textHi': BkColors.textHi,
      'textLo': BkColors.textLo,
    };

    test('the doc table was found and has the nine tokens', () {
      expect(expected.keys.toSet(), actual.keys.toSet());
    });
    for (final name in actual.keys) {
      test(name, () => expect(actual[name], expected[name]));
    }
  });

  test('radii follow the module spec and VISUAL_SPEC', () {
    expect(BkRadii.sheet, 28);
    expect(BkRadii.card, 16);
    expect(BkRadii.pill, 28);
    expect(BkRadii.button, 999);
    expect(BkRadii.tile, 12);
    expect(BkRadii.cover, 8);
    expect(BkRadii.sheetTop.topLeft.x, 28);
    expect(BkRadii.sheetTop.bottomLeft, Radius.zero);
  });

  test('spacing is a 4-pt scale', () {
    expect(BkSpacing.scale, [4, 8, 12, 16, 20, 24, 32, 40, 48]);
    for (final s in BkSpacing.scale) {
      expect(s % 4, 0);
    }
  });

  test('shadows', () {
    expect(BkShadows.neubrutalist.offset, const Offset(4, 4));
    expect(BkShadows.neubrutalist.blurRadius, 0);
    expect(BkShadows.neubrutalist.color, BkColors.tealDeep);
    expect(BkShadows.cover.offset, const Offset(0, 8));
    expect(BkShadows.cover.blurRadius, 20);
    expect(BkShadows.cover.color.a, closeTo(0.45, 0.005));
    expect(BkShadows.coverLift.offset, const Offset(0, 16));
    expect(BkShadows.coverLift.blurRadius, 32);
    expect(BkShadows.coverLift.color.a, closeTo(0.55, 0.005));
  });

  test('motion durations and curve', () {
    expect(BkMotion.fast, const Duration(milliseconds: 120));
    expect(BkMotion.base, const Duration(milliseconds: 220));
    expect(BkMotion.slow, const Duration(milliseconds: 360));
    expect(BkMotion.curve, Curves.easeOutCubic);
  });
}
