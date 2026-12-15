import 'package:boooookkkss/features/reader/jump_back_chip.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

double _opacity(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const Key('reader.jumpBack')))
    .opacity;

void main() {
  setUpAll(loadDesignSystemFonts);

  late ReaderHarness h;
  Anchor chapter(int c) => Anchor(bookId: h.bookId, chapter: c, offset: 0);

  Future<Anchor> jump(WidgetTester tester) async {
    h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final origin = h.position!;
    h.controller.goTo(chapter(2));
    await h.settle(tester, rounds: 3);
    return origin;
  }

  testWidgets('the chip appears after a long jump and tapping it goes back', (
    tester,
  ) async {
    expect(find.byType(JumpBackChip), findsNothing);
    final origin = await jump(tester);
    expect(_opacity(tester), 1);
    expect(find.text('Back to where you were'), findsOneWidget);
    await tester.tap(find.byType(JumpBackChip));
    await h.settle(tester, rounds: 3);
    expect(h.position, origin);
    expect(_opacity(tester), 0, reason: 'the trail is empty again');
    await h.settle(tester, rounds: 30);
  });

  testWidgets('a hop that adds no trail shows no chip', (tester) async {
    h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final here = h.position!;
    h.controller.goTo(
      Anchor(bookId: h.bookId, chapter: here.chapter, offset: here.offset + 50),
    );
    await h.settle(tester, rounds: 3);
    expect(_opacity(tester), 0);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the chip fades after eight seconds', (tester) async {
    await jump(tester);
    expect(_opacity(tester), 1);
    await tester.pump(jumpBackChipLifetime + const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(_opacity(tester), 0);
    expect(h.controller.canGoBack, isTrue, reason: 'the trail stays');
    await h.settle(tester, rounds: 30);
  });

  testWidgets('Alt+Left goes back', (tester) async {
    final origin = await jump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await h.settle(tester, rounds: 3);
    expect(h.position, origin);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the mouse Back button goes back when there is a trail', (
    tester,
  ) async {
    final origin = await jump(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      mouse.down(const Offset(200, 300), buttons: kBackMouseButton),
    );
    await tester.sendEventToBinding(mouse.up());
    await h.settle(tester, rounds: 3);
    expect(h.position, origin);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the sheet has a Back action while there is a trail', (
    tester,
  ) async {
    final origin = await jump(tester);
    h.controller.toggleChrome();
    await h.settle(tester, rounds: 3);
    expect(_opacity(tester), 0, reason: 'the sheet takes over from the chip');
    expect(find.byKey(const Key('sheet.back')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet.back')));
    await h.settle(tester, rounds: 3);
    expect(h.position, origin);
    await h.settle(tester, rounds: 30);
  });

  for (final theme in [ReaderThemes.ink, ReaderThemes.paper]) {
    testWidgets('golden: chip in ${theme.id}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: theme.background,
            body: Center(
              child: RepaintBoundary(
                key: const Key('shot'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: JumpBackChip(theme: theme, onTap: () {}),
                ),
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/jump_back_chip_${theme.id}.png'),
      );
    });
  }
}
