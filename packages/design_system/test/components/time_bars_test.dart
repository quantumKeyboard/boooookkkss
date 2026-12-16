import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const rows = [
  TimeBarRow(label: 'Pride and Prejudice', value: '12 h 40 m', fraction: 1),
  TimeBarRow(
    label: 'Moby-Dick; or, The Whale, an unusually long title',
    value: '6 h',
    fraction: 0.47,
  ),
  TimeBarRow(label: 'Emma', value: '45 m', fraction: 0.06),
];

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('a row per book with its value, and one semantics label each', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: SizedBox(width: 320, child: TimeBars(rows: rows)),
        ),
      ),
    );
    expect(find.text('Pride and Prejudice'), findsOneWidget);
    expect(find.text('12 h 40 m'), findsOneWidget);
    expect(find.byType(GradientProgressBar), findsNWidgets(3));
    expect(find.bySemanticsLabel('Emma, 45 m'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a row with onTap is a button, the others are not', (
    tester,
  ) async {
    var tapped = '';
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: SizedBox(
            width: 320,
            child: TimeBars(
              rows: [
                TimeBarRow(
                  label: 'Emma',
                  value: '45 m',
                  fraction: 1,
                  onTap: () => tapped = 'emma',
                ),
                const TimeBarRow(
                  label: 'Persuasion',
                  value: '9 m',
                  fraction: 0.2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Persuasion'));
    expect(tapped, '');
    await tester.tap(find.text('Emma'));
    expect(tapped, 'emma');
  });

  testWidgets('empty text', (tester) async {
    await tester.pumpWidget(
      goldenApp(const GoldenSurface(child: TimeBars(rows: []))),
    );
    expect(find.text('Nothing read yet'), findsOneWidget);
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: TimeBars(rows: [], emptyText: 'No books'),
        ),
      ),
    );
    expect(find.text('No books'), findsOneWidget);
  });

  testWidgets('does not overflow at text scale 1.3 in a narrow column', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: goldenApp(
          const GoldenSurface(
            child: SizedBox(width: 200, child: TimeBars(rows: rows)),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: bars', (tester) async {
    tester.view
      ..physicalSize = const Size(380, 200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(
        const GoldenSurface(
          child: SizedBox(width: 320, child: TimeBars(rows: rows)),
        ),
      ),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/time_bars.png'),
    );
  });
}
