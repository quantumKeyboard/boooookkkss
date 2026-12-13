import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets(
    '28 dp above and below, a 20 dp icon between two flexible rules',
    (tester) async {
      await tester.pumpWidget(
        goldenApp(
          const GoldenSurface(
            padding: 0,
            child: SizedBox(
              width: 320,
              child: OrnamentDivider(icon: OrnamentIcon.spectacles),
            ),
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(OrnamentDivider)),
        const Size(320, 20 + 56),
      );
      expect(tester.getSize(find.byType(CustomPaint).last), const Size(20, 20));
    },
  );

  test('there are four ornament icons', () {
    expect(OrnamentIcon.values.map((e) => e.name), [
      'spectacles',
      'openBook',
      'quill',
      'bookmark',
    ]);
  });

  testWidgets('golden: all four icons', (tester) async {
    tester.view
      ..physicalSize = const Size(380, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: SizedBox(
            width: 332,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final i in OrnamentIcon.values) OrnamentDivider(icon: i),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/ornament_divider.png'),
    );
  });

  testWidgets('golden: the icons enlarged 6x to check the drawings', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(600, 190)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final i in OrnamentIcon.values) ...[
                SizedBox(
                  width: 120,
                  height: 120,
                  child: CustomPaint(
                    painter: OrnamentIconPainter(i, strokeWidth: 1.5),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/ornament_icons_large.png'),
    );
  });
}
