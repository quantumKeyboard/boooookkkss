import 'package:boooookkkss/features/reader/reader_header.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

double _chromeOpacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const Key('reader.chrome')))
    .opacity;

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('a centre tap toggles the header; edges do not', (tester) async {
    final h = ReaderHarness(FakeBookDocument(title: 'Emma'));
    await h.pump(tester, size: const Size(400, 800)); // taps above the sheet
    expect(_chromeOpacity(tester), 0);
    await tester.tapAt(const Offset(200, 200));
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 1);
    expect(find.text('Emma'), findsOneWidget);
    await tester.tapAt(const Offset(20, 200));
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 1);
    await tester.tapAt(const Offset(200, 200));
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 0);
  });

  testWidgets('scrolling hides the header', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    h.controller.toggleChrome();
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 1);
    // Above the sheet.
    await tester.dragFrom(const Offset(200, 300), const Offset(0, -200));
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 0);
  });

  testWidgets('× closes the reader', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    h.controller.toggleChrome();
    await h.settle(tester, rounds: 2);
    await tester.tap(find.byKey(const Key('reader.close')));
    await h.settle(tester, rounds: 4);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('Esc hides the chrome, then closes; PageDown moves on', (
    tester,
  ) async {
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await h.settle(tester, rounds: 6);
    expect(h.position!.offset, greaterThan(0));

    h.controller.toggleChrome();
    await h.settle(tester, rounds: 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await h.settle(tester, rounds: 2);
    expect(_chromeOpacity(tester), 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await h.settle(tester, rounds: 4);
    expect(find.text('home'), findsOneWidget);
  });

  for (final theme in [ReaderThemes.ink, ReaderThemes.paper]) {
    testWidgets('golden: header in ${theme.name}', (tester) async {
      tester.view
        ..physicalSize = const Size(412, 56)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: theme.background,
            body: Align(
              alignment: Alignment.topCenter,
              child: ReaderHeader(
                title: 'Pride and Prejudice — a very long title that has to ellipsize',
                theme: theme,
                onSettings: () {},
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byType(ReaderHeader),
        matchesGoldenFile('goldens/reader_header_${theme.id}.png'),
      );
    });
  }
}
