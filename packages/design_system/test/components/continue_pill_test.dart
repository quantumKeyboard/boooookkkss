import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  Widget pill({
    VoidCallback? onOpen,
    ImageProvider? cover,
    double width = 380,
  }) => goldenApp(
    GoldenSurface(
      padding: 56,
      child: SizedBox(
        width: width,
        child: ContinuePill(
          title: 'Pride and Prejudice',
          caption: 'Continue reading from page 22',
          cover: cover,
          onOpen: onOpen ?? () {},
        ),
      ),
    ),
  );

  testWidgets('is 72 dp high and shows title and caption in caps', (
    tester,
  ) async {
    await tester.pumpWidget(pill());
    expect(tester.getSize(find.byType(ContinuePill)).height, 72);
    expect(find.text('PRIDE AND PREJUDICE'), findsOneWidget);
    expect(find.text('CONTINUE READING FROM PAGE 22'), findsOneWidget);
  });

  testWidgets('the pill and the play button both open the reader', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(pill(onOpen: () => opened++));
    await tester.tap(find.text('PRIDE AND PREJUDICE'));
    expect(opened, 1);
    final pillBox = tester.getRect(find.byType(ContinuePill));
    // The play button sits at the right end.
    await tester.tapAt(pillBox.centerRight - const Offset(32, 0));
    expect(opened, 2);
  });

  testWidgets('a long title stays on one line at text scale 1.3', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
        child: pill(width: 300),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ContinuePill)).height, 72);
  });

  testWidgets('golden: with a cover, pressed, and without a cover', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(520, 360)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late MemoryImage img;
    await tester.runAsync(() async => img = await makeTestCover());
    Widget p(ImageProvider? c) => SizedBox(
      width: 380,
      child: ContinuePill(
        title: 'Pride and Prejudice',
        caption: 'Continue reading from page 22',
        cover: c,
        onOpen: () {},
      ),
    );
    await tester.pumpWidget(
      goldenApp(
        GoldenSurface(
          padding: 56,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [p(img), const SizedBox(height: 56), p(null)],
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(img, tester.element(find.byType(GoldenSurface))),
    );
    await tester.pump();
    // Press the lower (cover-less) pill and hold.
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(ContinuePill).last),
    );
    await tester.pump();
    await expectLater(
      find.byType(GoldenSurface),
      matchesGoldenFile('../goldens/continue_pill.png'),
    );
    await gesture.up();
  });
}
