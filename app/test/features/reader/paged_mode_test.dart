import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

int _pageOnScreen(WidgetTester tester) => tester
    .state<PagedReaderViewState>(find.byType(PagedReaderView))
    .currentPage!;

Future<void> _setMode(
  WidgetTester tester,
  ReaderHarness h,
  ReadingMode mode,
) async {
  await h.resolve(
    tester,
    h.controller.setPrefs(h.state!.prefs.copyWith(mode: mode)),
  );
  await h.settle(tester, rounds: 4);
}

void main() {
  testWidgets('scroll → paged → scroll keeps the anchor, without a relayout', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester);
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -1234));
    await h.settle(tester);
    final anchor = h.position!;
    final layouts = doc.layouts.length;

    await _setMode(tester, h, ReadingMode.paged);
    expect(find.byType(PagedReaderView), findsOneWidget);
    final located = await h.resolve(
      tester,
      h.state!.layout!.geometry.locate(anchor),
    );
    expect(_pageOnScreen(tester), located.page);
    expect(h.position, anchor);

    await _setMode(tester, h, ReadingMode.scroll);
    expect(find.byType(ScrollReaderView), findsOneWidget);
    final view = tester.state<ScrollReaderViewState>(
      find.byType(ScrollReaderView),
    );
    final top = view.topOfViewport();
    expect((top.page, top.y), (located.page, located.y));
    expect(h.position, anchor);
    expect(doc.layouts.length, layouts);
  });

  testWidgets(
    'pages turn by swipe, edge tap and keys; blank pages are skipped',
    (tester) async {
      final doc = FakeBookDocument(emptyPages: {0, 5});
      final h = ReaderHarness(doc);
      await h.pump(tester);
      await _setMode(tester, h, ReadingMode.paged);
      expect(
        _pageOnScreen(tester),
        1,
        reason: 'the book opens at its first text',
      );

      await tester.fling(
        find.byType(PagedReaderView),
        const Offset(-300, 0),
        1000,
      );
      await h.settle(tester, rounds: 4);
      expect(_pageOnScreen(tester), 2);
      expect(h.position!.offset, 2 * 100);

      await tester.tapAt(const Offset(380, 300)); // right edge
      await h.settle(tester, rounds: 4);
      expect(_pageOnScreen(tester), 3);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await h.settle(tester, rounds: 4);
      expect(_pageOnScreen(tester), 4);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await h.settle(tester, rounds: 4);
      expect(_pageOnScreen(tester), 6, reason: 'page 5 is blank');
      expect((h.position!.chapter, h.position!.offset), (1, 200));

      await tester.tapAt(const Offset(20, 300)); // left edge
      await h.settle(tester, rounds: 4);
      expect(_pageOnScreen(tester), 4);

      await tester.fling(
        find.byType(PagedReaderView),
        const Offset(300, 0),
        1000,
      );
      await tester.fling(
        find.byType(PagedReaderView),
        const Offset(300, 0),
        1000,
      );
      await tester.fling(
        find.byType(PagedReaderView),
        const Offset(300, 0),
        1000,
      );
      await tester.fling(
        find.byType(PagedReaderView),
        const Offset(300, 0),
        1000,
      );
      await h.settle(tester, rounds: 8);
      expect(
        _pageOnScreen(tester),
        1,
        reason: 'cannot turn back onto blank page 0',
      );
    },
  );

  testWidgets('a page fills the screen uncropped, its neighbours prefetch', (
    tester,
  ) async {
    final doc = FakeBookDocument();
    final h = ReaderHarness(doc);
    await h.pump(tester);
    await _setMode(tester, h, ReadingMode.paged);
    final tiles = tester.widgetList<PageTiles>(
      find.byType(PageTiles, skipOffstage: false),
    );
    expect(tiles.map((t) => t.page).toSet(), {0, 1});
    expect(tiles.every((t) => t.cropTop == 0 && t.cropBottom == 600), isTrue);
  });

  testWidgets('the mode is kept per book', (tester) async {
    final doc = FakeBookDocument();
    final h = ReaderHarness(doc)..closeDb = false;
    await h.pump(tester);
    await _setMode(tester, h, ReadingMode.paged);
    await h.close(tester);
    final again = ReaderHarness(doc, db: h.db);
    await again.pump(tester);
    expect(find.byType(PagedReaderView), findsOneWidget);
  });
}
