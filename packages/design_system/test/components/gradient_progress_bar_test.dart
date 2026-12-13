import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Finder get _fill => find.descendant(
  of: find.byType(GradientProgressBar),
  matching: find.byType(DecoratedBox),
);

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<void> pumpBar(WidgetTester tester, double v, {bool reduce = false}) =>
      tester.pumpWidget(
        goldenApp(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: GoldenSurface(
              padding: 0,
              size: const Size(300, 8),
              child: GradientProgressBar(value: v),
            ),
          ),
        ),
      );

  testWidgets(
    'is 8 dp tall; the fill is value × width and uses the brand gradient',
    (tester) async {
      await pumpBar(tester, 0.43);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(GradientProgressBar)).height, 8);
      expect(tester.getSize(_fill).width, closeTo(0.43 * 300, 0.5));
      final box =
          tester.widget<DecoratedBox>(_fill).decoration as BoxDecoration;
      expect(box.gradient, BkGradients.brand);
    },
  );

  testWidgets('0 shows the track only; values are clamped', (tester) async {
    await pumpBar(tester, 0);
    await tester.pumpAndSettle();
    expect(_fill, findsNothing);
    await pumpBar(tester, 1.7);
    await tester.pumpAndSettle();
    expect(tester.getSize(_fill).width, 300);
    await pumpBar(tester, -1);
    await tester.pumpAndSettle();
    expect(_fill, findsNothing);
    await pumpBar(tester, double.nan);
    await tester.pumpAndSettle();
    expect(_fill, findsNothing);
  });

  testWidgets('animates on change, but not under reduce-motion', (
    tester,
  ) async {
    await pumpBar(tester, 0.2);
    await tester.pumpAndSettle();
    await pumpBar(tester, 0.8);
    await tester.pump(const Duration(milliseconds: 60));
    final mid = tester.getSize(_fill).width;
    expect(mid, greaterThan(0.2 * 300));
    expect(mid, lessThan(0.8 * 300));
    await tester.pumpAndSettle();

    await pumpBar(tester, 0.2, reduce: true);
    await tester.pump();
    expect(tester.getSize(_fill).width, closeTo(0.2 * 300, 0.5));
  });

  testWidgets('semantics report the percentage', (tester) async {
    await pumpBar(tester, 0.43);
    final data = tester
        .getSemantics(find.byType(GradientProgressBar))
        .getSemanticsData();
    expect(data.value, '43 percent');
  });

  testWidgets('golden: 0 %, 43 %, 100 %', (tester) async {
    tester.view
      ..physicalSize = const Size(380, 140)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: SizedBox(
            width: 332,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GradientProgressBar(value: 0),
                SizedBox(height: 24),
                GradientProgressBar(value: 0.43),
                SizedBox(height: 24),
                GradientProgressBar(value: 1),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/gradient_progress_bar.png'),
    );
  });
}
