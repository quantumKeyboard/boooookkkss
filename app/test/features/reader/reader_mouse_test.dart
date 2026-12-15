import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:boooookkkss/features/reader/reader_header.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

int _page(WidgetTester tester) => tester
    .state<PagedReaderViewState>(find.byType(PagedReaderView))
    .currentPage!;

double _chrome(WidgetTester tester) => tester
    .widget<AnimatedOpacity>(find.byKey(const Key('reader.chrome')))
    .opacity;

Future<void> _paged(WidgetTester tester, ReaderHarness h) async {
  await h.resolve(
    tester,
    h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
  );
  await h.settle(tester, rounds: 4);
}

/// A mouse click with [buttons] at [at].
Future<void> _click(
  WidgetTester tester,
  Offset at, {
  int buttons = kPrimaryButton,
}) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.down(at, buttons: buttons));
  await tester.sendEventToBinding(mouse.up());
  await tester.pump();
}

void main() {
  testWidgets('paged: right click next, Shift+right click previous', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    await _paged(tester, h);
    final first = _page(tester);

    await _click(tester, const Offset(50, 300), buttons: kSecondaryButton);
    await h.settle(tester, rounds: 4);
    expect(_page(tester), greaterThan(first), reason: 'right click = next');

    final second = _page(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _click(tester, const Offset(350, 300), buttons: kSecondaryButton);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await h.settle(tester, rounds: 4);
    expect(_page(tester), lessThan(second), reason: 'Shift = previous');
  });

  testWidgets('paged: Forward and Back buttons turn pages', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    await _paged(tester, h);
    final first = _page(tester);
    await _click(tester, const Offset(200, 300), buttons: kForwardMouseButton);
    await h.settle(tester, rounds: 4);
    expect(_page(tester), greaterThan(first));
    await _click(tester, const Offset(200, 300), buttons: kBackMouseButton);
    await h.settle(tester, rounds: 4);
    expect(_page(tester), first);
  });

  testWidgets(
    'a left click toggles the chrome in the middle and turns nothing',
    (tester) async {
      final h = ReaderHarness(FakeBookDocument());
      await h.pump(tester, size: const Size(400, 800));
      await _paged(tester, h);
      final first = _page(tester);
      expect(_chrome(tester), 0);
      await _click(tester, const Offset(380, 200)); // the right edge
      await h.settle(tester, rounds: 2);
      expect(_chrome(tester), 0, reason: 'sides do nothing for a mouse');
      expect(_page(tester), first, reason: 'no page turn on a left click');
      await _click(tester, const Offset(200, 200));
      await h.settle(tester, rounds: 2);
      expect(_chrome(tester), 1);
      await _click(tester, const Offset(200, 200));
      await h.settle(tester, rounds: 2);
      expect(_chrome(tester), 0);
      expect(_page(tester), first);
    },
  );

  testWidgets('scroll: right click moves the view down a page', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    final before = h.position!;
    await _click(tester, const Offset(200, 300), buttons: kSecondaryButton);
    await h.settle(tester, rounds: 6);
    expect(h.position!.compareTo(before), greaterThan(0));
  });

  testWidgets('touch taps keep the thirds', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    await _paged(tester, h);
    final first = _page(tester);
    await tester.tapAt(const Offset(380, 300));
    await h.settle(tester, rounds: 4);
    expect(_page(tester), greaterThan(first));
  });

  testWidgets('the header still reads the book title', (tester) async {
    final h = ReaderHarness(FakeBookDocument(title: 'Emma'));
    await h.pump(tester, size: const Size(400, 800));
    await _click(tester, const Offset(200, 200));
    await h.settle(tester, rounds: 2);
    expect(find.byType(ReaderHeader), findsOneWidget);
    expect(find.text('Emma'), findsOneWidget);
  });
}
