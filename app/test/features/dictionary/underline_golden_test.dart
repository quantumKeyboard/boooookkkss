import 'dart:ui' as ui;

import 'package:boooookkkss/features/dictionary/underline_painter.dart';
import 'package:boooookkkss/features/dictionary/vocab_underlines.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('golden: dotted underlines in the six reader themes', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1440, 960)
      ..devicePixelRatio = 4;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            for (final t in ReaderThemes.all)
              Expanded(
                child: ColoredBox(
                  color: t.background,
                  child: CustomPaint(
                    size: const Size(360, 40),
                    foregroundPainter: UnderlinePainter(
                      underlines: const [
                        VocabUnderline(
                          chapter: 0,
                          start: 0,
                          end: 7,
                          rects: [ui.Rect.fromLTWH(20, 6, 70, 22)],
                        ),
                        VocabUnderline(
                          chapter: 0,
                          start: 8,
                          end: 11,
                          rects: [ui.Rect.fromLTWH(110, 6, 30, 22)],
                        ),
                      ],
                      cropTop: 0,
                      scale: 1,
                      color: t.accent,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: 20),
                        child: Container(
                          width: 120,
                          height: 12,
                          color: t.text.withValues(alpha: 0.25),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await expectLater(
      find.byType(Column),
      matchesGoldenFile('goldens/underlines.png'),
    );
  });
}
