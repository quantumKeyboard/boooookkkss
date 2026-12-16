// Auto-scroll on a real device (T739): open a real book, start it with Ctrl+Space (Windows) or the reader sheet,
// watch the reading position move, pause it with a touch, change the speed from the HUD, stop it and see the screen
// stay put.
//
//   cd app && flutter test integration_test/autoscroll_test.dart -d windows
//   cd app && flutter test integration_test/autoscroll_test.dart -d emulator-5554
import 'dart:io';

import 'package:boooookkkss/features/reader/auto_scroll_controller.dart';
import 'package:boooookkkss/features/reader/auto_scroll_hud.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:material_ui/material_ui.dart';

import 'support/books.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets('auto-scroll: start, move, pause on touch, speed, stop', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('bk_auto_');
    final path = testBook(dir, epub: true);
    await pumpApp(tester, dir, () => path);
    final opened = await openAndTime(
      tester,
      find.byKey(HomeScreen.openBookButtonKey),
    );
    final r = opened.reader;
    await settle(tester);
    final control = r.container.read(autoScrollProvider(r.bookId).notifier);
    bool running() => r.container.read(autoScrollProvider(r.bookId)).running;
    double pixels() => tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .pixels;

    // Start with the keyboard where there is one, else through the controller (the sheet action is widget-tested).
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    } else {
      control.start();
    }
    await settle(tester, frames: 4);
    expect(running(), isTrue);
    // The screen is held awake while it runs (the real plugin on this platform; T736).
    expect(
      await WakelockPlus.enabled,
      isTrue,
      reason: 'the screen stays on while auto-scroll runs',
    );
    expect(find.byKey(AutoScrollHud.stopKey), findsOneWidget);

    // It moves on its own, at about 16 px/s at the normal speed (20 pt text, line height 1.6).
    final from = pixels();
    await pumpUntil(tester, () => pixels() > from + 30, what: 'movement');
    final moved = pixels() - from;
    report('AUTOSCROLL moved $moved px; position ${r.state.position}');

    // A touch pauses it; it picks up again 1.5 s after the finger lifts.
    final g = await tester.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, -40));
    await tester.pump(const Duration(milliseconds: 100));
    final held = pixels();
    await settle(tester, frames: 20); // one second
    expect(pixels(), held, reason: 'paused while the finger is down');
    await g.up();
    await pumpUntil(tester, () => pixels() > held + 20, what: 'it resumes');

    // The HUD changes the speed.
    final before = r.container.read(autoScrollProvider(r.bookId)).step;
    if (defaultTargetPlatform == TargetPlatform.windows) {
      // The HUD faded after 3 s; a mouse move brings it back.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(300, 200));
      await mouse.moveTo(const Offset(320, 220));
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(AutoScrollHud.fasterKey));
      await mouse.removePointer();
    } else {
      control.faster(); // a tap on a touch screen also shows the HUD; the buttons are widget-tested
    }
    await settle(tester, frames: 4);
    expect(r.container.read(autoScrollProvider(r.bookId)).step, before + 1);

    // Stop: the screen stays put.
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(300, 200));
      await mouse.moveTo(const Offset(320, 220));
      await settle(tester, frames: 8);
      await tester.tap(find.byKey(AutoScrollHud.stopKey));
      await mouse.removePointer();
    } else {
      control.stop();
    }
    await settle(tester, frames: 4);
    expect(running(), isFalse);
    await settle(tester, frames: 6);
    expect(
      await WakelockPlus.enabled,
      isFalse,
      reason: 'the screen may sleep again once it stops',
    );
    final stopped = pixels();
    await settle(tester, frames: 30);
    expect(pixels(), stopped);
    await closeReader(tester, r);
  });
}
