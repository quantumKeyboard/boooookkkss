import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum Range { week, month, year }

Widget chips(Range selected, ValueChanged<Range> on, {double width = 300}) =>
    goldenApp(
      GoldenSurface(
        child: SizedBox(
          width: width,
          child: SegmentedChips<Range>(
            keyPrefix: 'range',
            values: Range.values,
            selected: selected,
            label: (r) => switch (r) {
              Range.week => 'Week',
              Range.month => 'Month',
              Range.year => 'Year',
            },
            onSelected: on,
          ),
        ),
      ),
    );

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('tapping a segment reports it', (tester) async {
    Range? got;
    await tester.pumpWidget(chips(Range.week, (r) => got = r));
    await tester.tap(find.byKey(const Key('range.Year')));
    expect(got, Range.year);
    await tester.tap(find.byKey(const Key('range.Month')));
    expect(got, Range.month);
  });

  testWidgets('the selected segment is marked for accessibility', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(chips(Range.month, (_) {}));
    expect(
      tester.getSemantics(find.byKey(const Key('range.Month'))),
      matchesSemantics(
        label: 'Month',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        hasEnabledState: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('text scale 1.3 in a narrow space does not overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: chips(Range.week, (_) {}, width: 160),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: second segment selected', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 100)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(chips(Range.month, (_) {}));
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/segmented_chips.png'),
    );
  });
}
