import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const week = [
  BarChartBar(label: 'M', value: 20, tooltip: 'Mon 7 Dec · 20 min'),
  BarChartBar(label: 'T', value: 0, tooltip: 'Tue 8 Dec · none'),
  BarChartBar(label: 'W', value: 42, tooltip: 'Wed 9 Dec · 42 min'),
  BarChartBar(label: 'T', value: 5, tooltip: 'Thu 10 Dec · 5 min'),
  BarChartBar(label: 'F', value: 60, tooltip: 'Fri 11 Dec · 1 h'),
  BarChartBar(label: 'S', value: 33, tooltip: 'Sat 12 Dec · 33 min'),
  BarChartBar(label: 'S', value: 12, tooltip: 'Sun 13 Dec · 12 min'),
];

Widget chart({
  List<BarChartBar> bars = week,
  double width = 320,
  String caption = 'Total 2 h 52 min',
  String? topLabel = '1 h',
  int labelEvery = 1,
  ValueChanged<int?>? onSelected,
}) => goldenApp(
  GoldenSurface(
    child: SizedBox(
      width: width,
      child: BarChart(
        bars: bars,
        caption: caption,
        topLabel: topLabel,
        labelEvery: labelEvery,
        onSelected: onSelected,
      ),
    ),
  ),
);

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('shows the caption, and the tooltip of the tapped bar', (
    tester,
  ) async {
    int? picked = -1;
    await tester.pumpWidget(chart(onSelected: (i) => picked = i));
    expect(find.text('Total 2 h 52 min'), findsOneWidget);
    final box = tester.getRect(find.byType(CustomPaint).last);
    // The third of seven slots.
    await tester.tapAt(Offset(box.left + box.width * (2.5 / 7), box.top + 40));
    await tester.pump();
    expect(find.text('Wed 9 Dec · 42 min'), findsOneWidget);
    expect(picked, 2);
    expect(find.text('Total 2 h 52 min'), findsNothing);
  });

  testWidgets('hover shows a tooltip and leaving clears it', (tester) async {
    await tester.pumpWidget(chart());
    final box = tester.getRect(find.byType(CustomPaint).last);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset(box.left + 5, box.top + 40));
    await tester.pump();
    await mouse.moveTo(Offset(box.right - 5, box.top + 40));
    await tester.pump();
    expect(find.text('Sun 13 Dec · 12 min'), findsOneWidget);
    await mouse.moveTo(const Offset(5, 5));
    await tester.pump();
    expect(find.text('Total 2 h 52 min'), findsOneWidget);
    await mouse.removePointer();
  });

  testWidgets('no bars, or only zeros, show the empty text', (tester) async {
    await tester.pumpWidget(chart(bars: const []));
    expect(find.text('Nothing read yet'), findsOneWidget);
    await tester.pumpWidget(
      chart(
        bars: const [BarChartBar(label: 'M', value: 0, tooltip: 'none')],
      ),
    );
    expect(find.text('Nothing read yet'), findsOneWidget);
  });

  testWidgets('one bar and a very wide list do not throw', (tester) async {
    await tester.pumpWidget(
      chart(
        bars: const [BarChartBar(label: 'x', value: 1, tooltip: 't')],
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      chart(
        width: 360,
        labelEvery: 6,
        bars: [
          for (var i = 0; i < 24; i++)
            BarChartBar(label: '$i', value: i.toDouble(), tooltip: '$i h'),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('long labels and text scale 1.3 do not overflow', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: chart(
          width: 220,
          bars: [
            for (var i = 0; i < 7; i++)
              BarChartBar(
                label: 'Wednesday $i',
                value: i + 1.0,
                tooltip:
                    'A very long tooltip for the bar number $i of the week',
              ),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  group('goldens', () {
    Future<void> shot(
      WidgetTester tester,
      Widget w,
      Size size,
      String name,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(w);
      await expectLater(
        find.byType(GoldenSurface),
        matchesGoldenFile('../goldens/$name.png'),
      );
    }

    testWidgets('phone', (tester) async {
      await shot(tester, chart(), const Size(380, 240), 'bar_chart');
    });

    testWidgets('desktop, 24 hours', (tester) async {
      await shot(
        tester,
        chart(
          width: 640,
          labelEvery: 3,
          topLabel: '40 min',
          caption: 'You read most in the evening',
          bars: [
            for (var i = 0; i < 24; i++)
              BarChartBar(
                label: '$i',
                value: (i >= 18 && i <= 22 ? 30 + i : (i % 5) * 3).toDouble(),
                tooltip: '$i:00 · min',
              ),
          ],
        ),
        const Size(700, 240),
        'bar_chart_24h',
      );
    });
  });
}
