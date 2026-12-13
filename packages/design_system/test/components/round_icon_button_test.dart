import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('tap calls onPressed; disabled does not', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: RoundIconButton(
            icon: Icons.settings_outlined,
            semanticLabel: 'Settings',
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(RoundIconButton));
    expect(taps, 1);

    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: RoundIconButton(
            icon: Icons.settings_outlined,
            semanticLabel: 'Settings',
            onPressed: null,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(RoundIconButton));
    expect(taps, 1);
  });

  testWidgets('is 40 dp drawn with a 48 dp hit area and a semantic label', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          padding: 0,
          child: RoundIconButton(
            icon: Icons.arrow_back,
            semanticLabel: 'Back',
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(RoundIconButton)), const Size(48, 48));
    expect(
      tester.getSize(
        find.descendant(
          of: find.byType(RoundIconButton),
          matching: find.byType(Container),
        ),
      ),
      const Size(40, 40),
    );
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
  });

  testWidgets('golden: default, pressed, disabled on a cover-coloured hero', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 140)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget btn(IconData i, VoidCallback? f) =>
        RoundIconButton(icon: i, semanticLabel: 'x', onPressed: f);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: BkGradients.hero(const Color(0xFF8A3B2E)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  btn(Icons.arrow_back, () {}),
                  const SizedBox(width: 24),
                  btn(Icons.settings_outlined, () {}),
                  const SizedBox(width: 24),
                  btn(Icons.more_horiz, () {}),
                  const SizedBox(width: 24),
                  btn(Icons.add, null),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // Press the third button and hold it.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(RoundIconButton).at(2)),
    );
    await tester.pump();
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/round_icon_button.png'),
    );
    await gesture.up();
  });
}
