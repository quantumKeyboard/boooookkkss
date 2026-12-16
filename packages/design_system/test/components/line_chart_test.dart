import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

List<LineChartPoint> pts(List<double?> v) => [
  for (var i = 0; i < v.length; i++)
    LineChartPoint(
      label: i % 2 == 0 ? 'W${i + 1}' : '',
      value: v[i],
      tooltip: v[i] == null
          ? 'W${i + 1} · no data'
          : 'W${i + 1} · ${v[i]} pages/h',
    ),
];

Widget chart(
  List<LineChartPoint> p, {
  double width = 320,
  String caption = 'Pages per hour',
  String? topLabel = '30',
  int labelEvery = 2,
}) => goldenApp(
  GoldenSurface(
    child: SizedBox(
      width: width,
      child: LineChart(
        points: p,
        caption: caption,
        topLabel: topLabel,
        labelEvery: labelEvery,
      ),
    ),
  ),
);

Finder plot(WidgetTester tester) => find.descendant(
  of: find.byType(LineChart),
  matching: find.byType(CustomPaint),
);

void main() {
  setUpAll(loadDesignSystemFonts);

  final trend = pts([12, 18, null, null, 25, 30, 22, null, 28, 24]);

  testWidgets('caption, then the tooltip of a tapped point', (tester) async {
    await tester.pumpWidget(chart(trend));
    expect(find.text('Pages per hour'), findsOneWidget);
    final box = tester.getRect(plot(tester).last);
    await tester.tapAt(Offset(box.left + box.width * 5.5 / 10, box.top + 30));
    await tester.pump();
    expect(find.text('W6 · 30.0 pages/h'), findsOneWidget);
    await tester.tapAt(Offset(box.left + box.width * 2.5 / 10, box.top + 30));
    await tester.pump();
    expect(find.text('W3 · no data'), findsOneWidget);
  });

  testWidgets('hover shows a tooltip and leaving clears it', (tester) async {
    await tester.pumpWidget(chart(trend));
    final box = tester.getRect(plot(tester).last);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(1, 1));
    await mouse.moveTo(Offset(box.left + 5, box.top + 30));
    await tester.pump();
    expect(find.text('W1 · 12.0 pages/h'), findsOneWidget);
    await mouse.moveTo(const Offset(2, 2));
    await tester.pump();
    expect(find.text('Pages per hour'), findsOneWidget);
    await mouse.removePointer();
  });

  testWidgets('no values show the empty text', (tester) async {
    await tester.pumpWidget(chart(pts([null, null, null])));
    expect(find.text('Not enough data yet'), findsOneWidget);
    await tester.pumpWidget(chart(const []));
    expect(find.text('Not enough data yet'), findsOneWidget);
  });

  testWidgets('one value, one point, all gaps between: no exceptions', (
    tester,
  ) async {
    await tester.pumpWidget(chart(pts([null, null, 5, null, null])));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(chart(pts([7])));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(chart(pts([0, 0, 0])));
    expect(tester.takeException(), isNull);
  });

  testWidgets('narrow, text scale 1.3: no overflow', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: chart(trend, width: 200),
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

    testWidgets('phone, with gaps', (tester) async {
      await shot(tester, chart(trend), const Size(380, 220), 'line_chart');
    });

    testWidgets('desktop, 26 weeks', (tester) async {
      await shot(
        tester,
        chart(
          pts([
            for (var i = 0; i < 26; i++)
              (i % 9 == 4) ? null : 15.0 + (i * 7) % 13 + i * 0.4,
          ]),
          width: 640,
          labelEvery: 5,
          topLabel: '40',
        ),
        const Size(700, 220),
        'line_chart_26w',
      );
    });
  });
}
