import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('shows value, label and caption; one merged semantics label', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: StatTile(
            value: '12',
            label: 'Books finished',
            caption: 'This year',
          ),
        ),
      ),
    );
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Books finished'), findsOneWidget);
    expect(find.text('This year'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Books finished, 12, This year'),
      findsOneWidget,
    );
  });

  testWidgets('has the hard offset shadow, 2 dp border and radius 12', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: StatTile(value: '3', label: 'Streak'),
        ),
      ),
    );
    final deco =
        tester
                .widget<DecoratedBox>(
                  find.descendant(
                    of: find.byType(StatTile),
                    matching: find.byType(DecoratedBox),
                  ),
                )
                .decoration
            as BoxDecoration;
    expect(deco.boxShadow, [BkShadows.neubrutalist]);
    expect(deco.borderRadius, BorderRadius.circular(12));
    expect(deco.border!.top.width, 2);
    expect(deco.border!.top.color, BkColors.line);
  });

  testWidgets('does not overflow at text scale 1.3 in a narrow tile', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: goldenApp(
          const GoldenSurface(
            child: SizedBox(
              width: 150,
              child: StatTile(
                value: '1,284',
                label: 'Pages read this month',
                caption: 'Up 12% on last month',
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: tile row, with and without caption', (tester) async {
    tester.view
      ..physicalSize = const Size(440, 220)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 180,
                child: StatTile(value: '12', label: 'Books finished'),
              ),
              SizedBox(width: 24),
              SizedBox(
                width: 180,
                child: StatTile(
                  value: '4.5 h',
                  label: 'Read this week',
                  caption: '+30 min on last week',
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/stat_tile.png'),
    );
  });
}
