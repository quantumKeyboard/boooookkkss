import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

void main() {
  late ReaderHarness h;
  Anchor a(int chapter, int offset) =>
      Anchor(bookId: h.bookId, chapter: chapter, offset: offset);

  Future<void> start(WidgetTester tester) async {
    h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
  }

  testWidgets('a jump to another chapter remembers where you were', (
    tester,
  ) async {
    await start(tester);
    final origin = h.position!;
    expect(h.state!.trailDepth, 0);
    expect(h.controller.canGoBack, isFalse);

    h.controller.goTo(a(2, 0));
    await h.settle(tester, rounds: 2);
    expect(h.state!.trailDepth, 1);
    expect(h.controller.canGoBack, isTrue);

    h.controller.goBack();
    await h.settle(tester, rounds: 2);
    expect(h.position, origin);
    expect(h.state!.trailDepth, 0);
    expect(h.controller.canGoBack, isFalse);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('a small hop in the same chapter does not', (tester) async {
    await start(tester);
    final here = h.position!;
    h.controller.goTo(a(here.chapter, here.offset + 200));
    await h.settle(tester, rounds: 2);
    expect(h.state!.trailDepth, 0);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('a long hop in the same chapter does', (tester) async {
    await start(tester);
    final here = h.position!;
    h.controller.goTo(a(here.chapter, here.offset + 5000));
    await h.settle(tester, rounds: 2);
    expect(h.state!.trailDepth, 1);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('goBack pops in reverse order and never pushes', (tester) async {
    await start(tester);
    final origin = h.position!;
    h.controller.goTo(a(1, 0));
    await h.settle(tester, rounds: 2);
    final second = h.position!;
    h.controller.goTo(a(2, 0));
    await h.settle(tester, rounds: 2);
    expect(h.state!.trailDepth, 2);

    h.controller.goBack();
    await h.settle(tester, rounds: 2);
    expect(h.position, second);
    expect(h.state!.trailDepth, 1);
    h.controller.goBack();
    await h.settle(tester, rounds: 2);
    expect(h.position, origin);
    expect(h.state!.trailDepth, 0);
    h.controller.goBack(); // nothing left: harmless
    await h.settle(tester, rounds: 2);
    expect(h.position, origin);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('jumping to where you already are adds nothing', (tester) async {
    await start(tester);
    h.controller.goTo(a(2, 0));
    await h.settle(tester, rounds: 2);
    h.controller.goTo(a(2, 0));
    await h.settle(tester, rounds: 2);
    expect(h.state!.trailDepth, 1);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('the trail is capped', (tester) async {
    await start(tester);
    for (var i = 0; i < 30; i++) {
      h.controller.goTo(a(i.isEven ? 2 : 1, 0));
      await h.settle(tester, rounds: 1);
    }
    expect(h.state!.trailDepth, lessThanOrEqualTo(20));
    await h.settle(tester, rounds: 30); // lets the position save finish
  });

  testWidgets('goBack drops a search highlight', (tester) async {
    await start(tester);
    h.controller.goTo(a(2, 0));
    await h.settle(tester, rounds: 2);
    h.controller.goBack();
    await h.settle(tester, rounds: 2);
    expect(h.state!.highlightedHit, isNull);
    await h.settle(tester, rounds: 30); // lets the position save finish
  });
}
