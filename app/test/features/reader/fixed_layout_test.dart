import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

FakeBookDocument _pdf() =>
    FakeBookDocument(format: BookFormat.pdf, chapters: 6, pagesPerChapter: 1);

ScrollReaderViewState _view(WidgetTester tester) =>
    tester.state<ScrollReaderViewState>(find.byType(ScrollReaderView));

double _firstScale(WidgetTester tester) =>
    tester.widget<PageTiles>(find.byType(PageTiles).first).scale;

void main() {
  testWidgets(
    'dark themes invert PDF text over the theme background; light ones do not',
    (tester) async {
      final h = ReaderHarness(_pdf());
      await h.pump(tester);
      var tile = tester.widget<PageTiles>(find.byType(PageTiles).first);
      expect(tile.invertText, isTrue); // Ink is the default
      expect(tile.background, ReaderThemes.ink.background);

      await h.resolve(
        tester,
        h.controller.setPrefs(h.state!.prefs.copyWith(themeId: 'paper')),
      );
      await h.settle(tester, rounds: 4);
      tile = tester.widget<PageTiles>(find.byType(PageTiles).first);
      expect(tile.invertText, isFalse);
      expect(tile.background, ReaderThemes.paper.background);
    },
  );

  testWidgets('Ctrl+wheel zooms a PDF and keeps the top of the page', (
    tester,
  ) async {
    final h = ReaderHarness(_pdf());
    await h.pump(tester);
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -700));
    await h.settle(tester, rounds: 4);
    final before = _view(tester).topOfViewport();
    expect(_firstScale(tester), 1);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(const Offset(200, 300)));
    await tester.sendEventToBinding(pointer.scroll(const Offset(0, -50)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await h.settle(tester, rounds: 4);

    expect(_view(tester).zoom, 1.25);
    final scales = tester
        .widgetList<PageTiles>(find.byType(PageTiles))
        .map((t) => t.scale);
    expect(scales, everyElement(1.25)); // tiles are requested at the new scale
    final after = _view(tester).topOfViewport();
    expect(after.page, before.page);
    expect(after.y, closeTo(before.y * 1.25, 1));
  });

  testWidgets('a pinch zooms', (tester) async {
    final h = ReaderHarness(_pdf());
    await h.pump(tester);
    final a = await tester.startGesture(const Offset(150, 300), pointer: 1);
    final b = await tester.startGesture(const Offset(250, 300), pointer: 2);
    await a.moveTo(const Offset(100, 300));
    await b.moveTo(const Offset(300, 300));
    await a.up();
    await b.up();
    await h.settle(tester, rounds: 4);
    expect(_view(tester).zoom, closeTo(2, 0.01));
  });

  testWidgets(
    'fit page shrinks a tall page to the screen and keeps the top page',
    (tester) async {
      final doc = _pdf()..pageH = 1200; // 400 × 1200 pt in a 400 × 600 viewport
      final h = ReaderHarness(doc);
      await h.pump(tester);
      expect(_firstScale(tester), 1);
      await tester.drag(find.byType(ScrollReaderView), const Offset(0, -1300));
      await h.settle(tester, rounds: 4);
      final before = _view(tester).topOfViewport();

      await h.resolve(
        tester,
        h.controller.setPrefs(h.state!.prefs.copyWith(fit: FixedFit.page)),
      );
      await h.settle(tester, rounds: 4);
      expect(_firstScale(tester), 0.5);
      final after = _view(tester).topOfViewport();
      expect(after.page, before.page);
      expect(after.y, closeTo(before.y * 0.5, 1));
    },
  );
}
