import 'package:boooookkkss/features/reader/auto_scroll.dart';
import 'package:boooookkkss/features/reader/auto_scroll_controller.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

void main() {
  var now = Duration.zero;

  Future<ReaderHarness> open(WidgetTester tester) async {
    now = Duration.zero;
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(
      tester,
      overrides: [autoScrollNowProvider.overrideWithValue(() => now)],
    );
    return h;
  }

  AutoScrollController control(ReaderHarness h) =>
      h.container.read(autoScrollProvider(h.bookId).notifier);

  AutoScrollState state(ReaderHarness h) =>
      h.container.read(autoScrollProvider(h.bookId));

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  /// Moves the clock and the frame clock together, in 100 ms frames.
  Future<void> run(WidgetTester tester, double seconds) async {
    for (var t = 0.0; t < seconds - 1e-9; t += 0.1) {
      now += const Duration(milliseconds: 100);
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  // The 1x speed of the default prefs: one line (20 pt x 1.6) every two seconds = 16 px/s.
  const px1x = 16.0;

  testWidgets('it advances in proportion to time and speed', (tester) async {
    final h = await open(tester);
    final from = offset(tester);
    control(h).start();
    await run(tester, 3);
    expect(offset(tester) - from, closeTo(3 * px1x, 2));

    control(h).faster(); // 1.5x
    final mid = offset(tester);
    await run(tester, 2);
    expect(offset(tester) - mid, closeTo(2 * px1x * 1.5, 2));
    control(h).stop();
    await h.settle(tester, rounds: 30);
  });

  testWidgets('it does not move before it is started or after it stops', (
    tester,
  ) async {
    final h = await open(tester);
    final from = offset(tester);
    await run(tester, 2);
    expect(offset(tester), from);
    control(h).start();
    await run(tester, 1);
    control(h).stop();
    final stopped = offset(tester);
    await run(tester, 2);
    expect(offset(tester), stopped);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('touching the page pauses it; it resumes 1.5 s after release', (
    tester,
  ) async {
    final h = await open(tester);
    control(h).start();
    await run(tester, 1);
    // A drag, not a tap (a tap in the middle would open the chrome, which holds it too).
    final g = await tester.startGesture(const Offset(200, 300));
    await g.moveBy(const Offset(0, -30));
    await tester.pump();
    final held = offset(tester);
    await run(tester, 3);
    expect(offset(tester), held, reason: 'finger down');
    await g.up();
    await run(tester, 1.3);
    expect(offset(tester), closeTo(held, 0.5), reason: 'inside the delay');
    await run(tester, 1.2);
    expect(offset(tester), greaterThan(held + 3));
    control(h).stop();
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the wheel and the keys pause it for 1.5 s', (tester) async {
    final h = await open(tester);
    control(h).start();
    await run(tester, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    final at = offset(tester);
    await run(tester, 1.2);
    expect(offset(tester), closeTo(at, 0.5));
    await run(tester, 1.6);
    expect(offset(tester), greaterThan(at + 3));
    control(h).stop();
    await h.settle(tester, rounds: 30);
  });

  testWidgets('it holds while the chrome is open and resumes after it closes', (
    tester,
  ) async {
    final h = await open(tester);
    control(h).start();
    await run(tester, 1);
    h.container
        .read(readerControllerProvider(h.bookId).notifier)
        .toggleChrome();
    await run(tester, 0.5);
    final held = offset(tester);
    await run(tester, 3);
    expect(offset(tester), held);
    h.container.read(readerControllerProvider(h.bookId).notifier).hideChrome();
    await run(tester, 1);
    expect(offset(tester), closeTo(held, 0.5));
    await run(tester, 2);
    expect(offset(tester), greaterThan(held + 3));
    control(h).stop();
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the reading position follows while it scrolls', (tester) async {
    final h = await open(tester);
    final before = h.position!;
    control(h).start();
    await run(tester, 40); // 640 px: more than a page
    control(h).stop();
    await h.settle(tester, rounds: 12);
    expect(h.position!.compareTo(before), greaterThan(0));
    await h.settle(tester, rounds: 30);
  });

  testWidgets('it stops at the end of the book', (tester) async {
    final h = await open(tester);
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    scroll.jumpTo(scroll.maxScrollExtent - 20);
    await tester.pump();
    control(h).start();
    await run(tester, 4);
    expect(state(h).running, isFalse);
    expect(state(h).stopped, AutoScrollStop.endOfBook);
    final at = offset(tester);
    await run(tester, 2);
    expect(offset(tester), at);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('ten minutes without input stops it', (tester) async {
    final h = await open(tester);
    control(h).start();
    await run(tester, 1);
    now += const Duration(minutes: 10);
    await tester.pump(const Duration(milliseconds: 16));
    expect(state(h).running, isFalse);
    expect(state(h).stopped, AutoScrollStop.idle);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('two fingers count as one hold until both lift', (tester) async {
    final h = await open(tester);
    control(h).start();
    final a = await tester.startGesture(const Offset(100, 300), pointer: 1);
    final b = await tester.startGesture(
      const Offset(300, 300),
      pointer: 2,
      kind: PointerDeviceKind.touch,
    );
    await a.up();
    await run(tester, 3);
    expect(state(h).touching, isTrue, reason: 'one finger is still down');
    await b.up();
    expect(state(h).touching, isFalse);
    control(h).stop();
    await h.settle(tester, rounds: 30);
  });
}
