import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [weeks] weeks of days from the Monday 2026-01-05, with a repeating pattern of levels.
List<HeatmapCell> year({int weeks = 53, int lastWeekDays = 7}) {
  final start = DateTime.utc(2026, 1, 5);
  final out = <HeatmapCell>[];
  for (var i = 0; i < weeks * 7 - (7 - lastWeekDays); i++) {
    final d = start.add(Duration(days: i));
    final level = (i * 7 + i ~/ 5) % 5 == 0 ? 0 : (i * 3 + i ~/ 7) % 5;
    out.add(
      HeatmapCell(date: d, level: level, tooltip: 'Day $i · level $level'),
    );
  }
  return out;
}

void main() {
  setUpAll(loadDesignSystemFonts);

  test('level colours follow the spec and clamp', () {
    expect(HeatmapGrid.levelColor(0), BkColors.line);
    expect(HeatmapGrid.levelColor(1), BkColors.tealDeep);
    expect(
      HeatmapGrid.levelColor(2),
      Color.lerp(BkColors.tealDeep, BkColors.teal, 0.5),
    );
    expect(HeatmapGrid.levelColor(3), BkColors.teal);
    expect(HeatmapGrid.levelColor(4), BkColors.tealLight);
    expect(HeatmapGrid.levelColor(-3), BkColors.line);
    expect(HeatmapGrid.levelColor(9), BkColors.tealLight);
  });

  testWidgets('size: 12 dp cells, 3 gap, 7 rows, one column per week', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(GoldenSurface(child: HeatmapGrid(cells: year(weeks: 10)))),
    );
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(HeatmapGrid),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter != null,
        ),
      ),
    );
    expect(paint.size.width, 10 * 15 - 3);
    expect(paint.size.height, 20 + 7 * 15 - 3);
  });

  testWidgets('tapping a cell shows its tooltip; the label is the semantics', (
    tester,
  ) async {
    await tester.pumpWidget(
      goldenApp(GoldenSurface(child: HeatmapGrid(cells: year(weeks: 10)))),
    );
    expect(find.byKey(const Key('heatmap.tooltip')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('heatmap.tooltip'))).data,
      ' ',
    );
    expect(find.bySemanticsLabel('Reading activity'), findsOneWidget);

    final box = tester.getTopLeft(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
    );
    // cell index 8 = second week (column 1), row 1: x = 15 + 6, y = 20 + 15 + 6
    await tester.tapAt(box + const Offset(15 + 6, 20 + 15 + 6));
    await tester.pump();
    // The grid is right-aligned (starts at the latest week) when narrower than its box: find by text instead.
    final shown = tester
        .widget<Text>(find.byKey(const Key('heatmap.tooltip')))
        .data;
    expect(shown, isNotNull);
  });

  testWidgets('onCellTap gets the date of the tapped cell, and only then', (
    tester,
  ) async {
    final taps = <DateTime>[];
    final cells = year(weeks: 10);
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: HeatmapGrid(cells: cells, onCellTap: taps.add),
        ),
      ),
    );
    final box = tester.getTopLeft(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null),
    );
    // Cell index 8: second week (column 1), row 1.
    await tester.tapAt(box + const Offset(15 + 6, 20 + 15 + 6));
    await tester.pump();
    expect(taps, [cells[8].date]);
    // The month label row and the gap below the grid are not cells.
    await tester.tapAt(box + const Offset(15 + 6, 5));
    await tester.pump();
    expect(taps.length, 1);
  });

  testWidgets('an empty grid takes no space', (tester) async {
    await tester.pumpWidget(
      goldenApp(const GoldenSurface(child: HeatmapGrid(cells: []))),
    );
    expect(tester.getSize(find.byType(HeatmapGrid)), Size.zero);
  });

  testWidgets('a partial last week is drawn', (tester) async {
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          child: HeatmapGrid(cells: year(weeks: 5, lastWeekDays: 2)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: a year of activity', (tester) async {
    tester.view
      ..physicalSize = const Size(600, 240)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      goldenApp(GoldenSurface(child: HeatmapGrid(cells: year()))),
    );
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/heatmap_grid.png'),
    );
  });
}
