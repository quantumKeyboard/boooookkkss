import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('28 dp top corners, 24 dp padding, surface fill', (tester) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          padding: 0,
          child: SizedBox(
            width: 300,
            child: BottomSheetSurface(child: SizedBox(height: 40)),
          ),
        ),
      ),
    );
    final box =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(BottomSheetSurface),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(box.color, BkColors.surface);
    expect(box.borderRadius, BkRadii.sheetTop);
    expect(
      tester.getSize(find.byType(BottomSheetSurface)),
      const Size(300, 88),
    );
  });

  testWidgets('golden: dark chrome and a reader-theme surface', (tester) async {
    tester.view
      ..physicalSize = const Size(380, 440)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget sheet(Color fill, Color text) => BottomSheetSurface(
      color: fill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('TEXT', style: BkText.sectionCaps.copyWith(color: text)),
          const SizedBox(height: 8),
          Text('Sheet body text', style: BkText.body.copyWith(color: text)),
        ],
      ),
    );
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          padding: 0,
          child: ColoredBox(
            color: BottomSheetSurface.scrim,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 24),
                SizedBox(
                  width: 380,
                  child: sheet(BkColors.surface, BkColors.textHi),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 380,
                  child: sheet(
                    ReaderThemes.paper.surface,
                    ReaderThemes.paper.text,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/bottom_sheet_surface.png'),
    );
  });
}
