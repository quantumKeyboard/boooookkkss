import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('is 22 × 34', (tester) async {
    await tester.pumpWidget(
      goldenApp(const GoldenSurface(padding: 0, child: Ribbon())),
    );
    expect(tester.getSize(find.byType(Ribbon)), const Size(22, 34));
  });

  testWidgets('golden: the ribbon alone, enlarged, and on a cover corner', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(330, 230)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late MemoryImage cover;
    await tester.runAsync(() async => cover = await makeTestCover());
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Transform.scale(
                scale: 4,
                alignment: Alignment.topLeft,
                child: const Ribbon(),
              ),
              const SizedBox(width: 120),
              SizedBox(
                width: 120,
                height: 180,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(BkRadii.cover),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image(image: cover, fit: BoxFit.cover),
                      const Positioned(top: 0, right: 10, child: Ribbon()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(cover, tester.element(find.byType(GoldenSurface)));
    });
    await tester.pump();
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/ribbon.png'),
    );
  });
}
