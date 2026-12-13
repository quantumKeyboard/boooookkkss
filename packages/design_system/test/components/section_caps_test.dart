import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('upper-cases its text and shows the count', (tester) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: SectionCaps('Where you left off', count: '12'),
        ),
      ),
    );
    expect(find.text('WHERE YOU LEFT OFF'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
  });

  testWidgets('section() pads 32 above and 12 below', (tester) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(padding: 0, child: SectionCaps.section('Fiction')),
      ),
    );
    final text = tester.getSize(find.text('FICTION'));
    expect(
      tester.getSize(find.byType(SectionCaps)).height,
      text.height + 32 + 12,
    );
  });

  testWidgets('golden', (tester) async {
    tester.view
      ..physicalSize = const Size(420, 200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionCaps('Currently reading'),
              SizedBox(height: 24),
              SectionCaps('Fiction / Classics', count: '24'),
              SizedBox(height: 24),
              SectionCaps('Where you left off'),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/section_caps.png'),
    );
  });
}
