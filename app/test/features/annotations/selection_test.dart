import 'package:boooookkkss/features/annotations/annotated_page.dart';
import 'package:boooookkkss/features/annotations/selection.dart';
import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

// Fake page p: chapter p ~/ 4, offsets (p % 4) * 100 + i, glyph i at x 20–30, page y 10 + 5i. Page 0 is cropped at
// its content top (10), so on screen glyph i spans y 5i..5i+5 in scroll mode.
const _text = 'hello world foo bar baz';

FakeBookDocument _doc() => FakeBookDocument(
  contentTop: 10,
  contentBottom: 510,
  text: (c) => c == 0 ? _text : 'x',
);

ReaderSelection? _sel(ReaderHarness h) =>
    h.container.read(readerSelectionProvider(h.bookId));

(int, int) _range(ReaderSelection s) => (s.start.offset, s.end.offset);

Offset _glyph(int i, {double x = 22, double top = 0}) =>
    Offset(x, top + 5.0 * i + 2.5);

Future<void> _mouseDrag(
  WidgetTester tester,
  ReaderHarness h,
  Offset from,
  Offset to,
) async {
  final g = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await h.settle(tester, rounds: 2);
  const steps = 6;
  for (var i = 1; i <= steps; i++) {
    await g.moveTo(Offset.lerp(from, to, i / steps)!);
    await h.settle(tester, rounds: 1);
  }
  await g.up();
  await h.settle(tester, rounds: 2);
}

void main() {
  test('caretAt and wordAt over page text', () {
    final glyphs = [
      for (var i = 0; i < _text.length; i++)
        Glyph(
          codeUnit: _text.codeUnitAt(i),
          chapter: 2,
          offset: 40 + i,
          box: _text[i] == ' '
              ? Rect(left: 10.0 * i, top: 0, right: 10.0 * i, bottom: 0)
              : Rect(left: 10.0 * i, top: 0, right: 10.0 * i + 10, bottom: 12),
        ),
    ];
    final text = PageText(glyphs: glyphs, imageBlocks: const []);
    expect(caretAt(text, const Offset(62, 6), 'b')!.offset, 46);
    expect(caretAt(text, const Offset(68, 6), 'b')!.offset, 47);
    // Below the line: still the nearest line.
    expect(caretAt(text, const Offset(1, 80), 'b')!.offset, 40);
    final w = wordAt(text, const Offset(75, 6), 'b')!;
    expect((w.start.offset, w.end.offset), (46, 51)); // "world"
    expect(w.start.chapter, 2);
  });

  testWidgets('a mouse drag selects from caret to caret and paints it', (
    tester,
  ) async {
    final h = ReaderHarness(_doc());
    await h.pump(tester, size: const Size(400, 800));
    await _mouseDrag(tester, h, _glyph(3), _glyph(8, x: 28));
    final s = _sel(h)!;
    expect(_range(s), (3, 9));
    expect(s.start.chapter, 0);
    expect(s.touch, isFalse);
    expect(find.byKey(const ValueKey('sel-0')), findsOneWidget);
    expect(h.state!.chromeVisible, isFalse);
    expect(find.byKey(const Key('selection.handle.end')), findsNothing);

    // A tap clears it (and does not show the chrome).
    await tester.tapAt(const Offset(200, 400));
    await h.settle(tester, rounds: 2);
    expect(_sel(h), isNull);
    expect(h.state!.chromeVisible, isFalse);
    expect(find.byKey(const ValueKey('sel-0')), findsNothing);
  });

  testWidgets('dragging upwards selects the same way; Escape clears', (
    tester,
  ) async {
    final h = ReaderHarness(_doc());
    await h.pump(tester, size: const Size(400, 800));
    await _mouseDrag(tester, h, _glyph(10, x: 28), _glyph(6));
    expect(_range(_sel(h)!), (6, 11));
    // Shift-click below (past the toolbar) extends the end.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tapAt(_glyph(40, x: 28), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await h.settle(tester, rounds: 2);
    expect(_range(_sel(h)!), (6, 41));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await h.settle(tester, rounds: 2);
    expect(_sel(h), isNull);
  });

  testWidgets('a long press selects the word; the end handle extends it', (
    tester,
  ) async {
    final h = ReaderHarness(_doc());
    await h.pump(tester, size: const Size(400, 800));
    await tester.longPressAt(_glyph(7)); // the 'o' of "world"
    await h.settle(tester, rounds: 4);
    final s = _sel(h)!;
    expect(_range(s), (6, 11));
    expect(s.touch, isTrue);

    final end = find.byKey(const Key('selection.handle.end'));
    expect(end, findsOneWidget);
    expect(find.byKey(const Key('selection.handle.start')), findsOneWidget);
    // Drag the end handle down to glyph 14 (the finger is aimed one handle above).
    final from = tester.getCenter(end);
    final g = await tester.startGesture(from);
    await g.moveTo(Offset(28, _glyph(14).dy + 20));
    await h.settle(tester, rounds: 2);
    await g.up();
    await h.settle(tester, rounds: 2);
    expect(_range(_sel(h)!), (6, 15));
  });

  testWidgets('selection works in paged mode; a mouse drag does not turn the '
      'page', (tester) async {
    final h = ReaderHarness(_doc());
    await h.pump(tester, size: const Size(400, 800));
    await h.resolve(
      tester,
      h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
    );
    await h.settle(tester, rounds: 6);
    final view = tester.state<PagedReaderViewState>(
      find.byType(PagedReaderView),
    );
    expect(view.currentPage, 0);
    // Paged pages are not cropped: glyph i at y 10 + 5i.
    await _mouseDrag(tester, h, _glyph(2, top: 10), _glyph(4, x: 300, top: 10));
    expect(_range(_sel(h)!), (2, 5));
    expect(view.currentPage, 0);
    expect(find.byType(AnnotatedPage), findsWidgets);
  });
}
