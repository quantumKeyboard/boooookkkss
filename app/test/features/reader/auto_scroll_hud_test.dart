import 'package:boooookkkss/features/reader/auto_scroll_controller.dart';
import 'package:boooookkkss/features/reader/auto_scroll_hud.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  Future<ReaderHarness> open(WidgetTester tester) async {
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(tester, size: const Size(400, 800));
    return h;
  }

  bool running(ReaderHarness h) =>
      h.container.read(autoScrollProvider(h.bookId)).running;
  int step(ReaderHarness h) =>
      h.container.read(autoScrollProvider(h.bookId)).step;
  double hudOpacity(WidgetTester tester) => tester
      .widget<AnimatedOpacity>(find.byKey(const Key('reader.autoScrollHud')))
      .opacity;
  String label(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(AutoScrollHud.labelKey)).data!;

  Future<void> ctrlSpace(WidgetTester tester, ReaderHarness h) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await h.settle(tester, rounds: 4);
  }

  testWidgets(
    'the sheet action starts it, closes the chrome and shows the HUD',
    (tester) async {
      final h = await open(tester);
      expect(find.byKey(const Key('reader.autoScrollHud')), findsOneWidget);
      expect(hudOpacity(tester), 0);
      h.controller.toggleChrome();
      await h.settle(tester, rounds: 4);
      expect(find.text('Auto-scroll'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sheet.autoScroll')));
      await h.settle(tester, rounds: 4);
      expect(running(h), isTrue);
      expect(h.state!.chromeVisible, isFalse);
      expect(hudOpacity(tester), 1);
      expect(label(tester), 'Normal');
      h.container.read(autoScrollProvider(h.bookId).notifier).stop();
      await h.settle(tester, rounds: 30);
    },
  );

  testWidgets('the HUD changes the speed and stops it', (tester) async {
    final h = await open(tester);
    await ctrlSpace(tester, h);
    await tester.tap(find.byKey(AutoScrollHud.fasterKey));
    await h.settle(tester, rounds: 3);
    expect(label(tester), 'Brisk');
    await tester.tap(find.byKey(AutoScrollHud.fasterKey));
    await h.settle(tester, rounds: 3);
    expect(label(tester), 'Fast');
    await tester.tap(find.byKey(AutoScrollHud.slowerKey));
    await h.settle(tester, rounds: 3);
    expect(label(tester), 'Brisk');
    await tester.tap(find.byKey(AutoScrollHud.stopKey));
    await h.settle(tester, rounds: 3);
    expect(running(h), isFalse);
    expect(hudOpacity(tester), 0);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('Ctrl+Space toggles; Up/Down set the speed; Esc stops', (
    tester,
  ) async {
    final h = await open(tester);
    await ctrlSpace(tester, h);
    expect(running(h), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await h.settle(tester, rounds: 3);
    expect(step(h), 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await h.settle(tester, rounds: 3);
    expect(step(h), 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await h.settle(tester, rounds: 4);
    expect(running(h), isFalse);
    expect(
      find.text('home'),
      findsNothing,
      reason: 'Esc stopped it, it did not close the book',
    );
    await ctrlSpace(tester, h);
    await ctrlSpace(tester, h);
    expect(running(h), isFalse);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the HUD fades after 3 s and returns on a mouse move', (
    tester,
  ) async {
    final h = await open(tester);
    await ctrlSpace(tester, h);
    expect(hudOpacity(tester), 1);
    await tester.pump(const Duration(seconds: 3, milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 300));
    expect(hudOpacity(tester), 0);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(100, 200));
    await mouse.moveTo(const Offset(120, 220));
    await tester.pump(const Duration(milliseconds: 300));
    expect(hudOpacity(tester), 1);
    await mouse.removePointer();
    h.container.read(autoScrollProvider(h.bookId).notifier).stop();
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the speed is remembered', (tester) async {
    final h = await open(tester);
    await ctrlSpace(tester, h);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await h.settle(tester, rounds: 4);
    final saved = await tester.runAsync(
      () => h.db.settings.get(autoScrollSettingsKey),
    );
    expect(saved, '5');
    h.container.read(autoScrollProvider(h.bookId).notifier).stop();
    await h.settle(tester, rounds: 30);

    // A new reader over the same database starts at that speed.
    final next = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
      db: h.db,
    )..closeDb = true;
    h.closeDb = false;
    await next.pump(tester, size: const Size(400, 800));
    expect(step(next), 5);
    await next.settle(tester, rounds: 30);
  });

  testWidgets('the paged view has no auto-scroll action', (tester) async {
    final h = await open(tester);
    await h.resolve(
      tester,
      h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
    );
    await h.settle(tester, rounds: 4);
    h.controller.toggleChrome();
    await h.settle(tester, rounds: 4);
    expect(find.byKey(const Key('sheet.autoScroll')), findsNothing);
    await ctrlSpace(tester, h);
    expect(running(h), isFalse);
    await h.settle(tester, rounds: 30);
  });

  for (final theme in [ReaderThemes.ink, ReaderThemes.paper]) {
    testWidgets('golden: HUD in ${theme.id}', (tester) async {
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
                  child: AutoScrollHud(
                    theme: theme,
                    step: 3,
                    onSlower: () {},
                    onFaster: () {},
                    onStop: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await expectLater(
        find.byKey(const Key('shot')),
        matchesGoldenFile('goldens/auto_scroll_hud_${theme.id}.png'),
      );
    });
  }
}
