import 'package:boooookkkss/features/reader/hit_highlight.dart';
import 'package:boooookkkss/features/reader/paged_reader_view.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/reader/search_sheet.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

Future<void> _openFromSheet(
  WidgetTester tester,
  ReaderHarness h,
  String key,
) async {
  await tester.tapAt(const Offset(200, 150));
  await h.settle(tester, rounds: 2);
  await tester.tap(find.byKey(Key(key)));
  await h.settle(tester, rounds: 6);
}

HitPainter? _painterOn(WidgetTester tester, int page) {
  final f = find.byKey(ValueKey('hit-$page'));
  if (f.evaluate().isEmpty) return null;
  return tester.widget<CustomPaint>(f).painter! as HitPainter;
}

void main() {
  // Page p of the fake: chapter p ~/ 4, offsets (p % 4) * 100 + i, glyph i at y 10 + 5i (5 pt lines).
  const hit = SearchHit(
    chapter: 1,
    start: 230,
    end: 234,
  ); // page 6, glyphs 30–33

  testWidgets('a search hit jumps to the top and its glyph boxes are painted', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510)
      ..searchHits = const [SearchHit(chapter: 0, start: 5, end: 9), hit];
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await _openFromSheet(tester, h, 'sheet.search');
    expect(find.byType(SearchSheet), findsOneWidget);

    await tester.enterText(find.byKey(const Key('search.field')), 'aaaa');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await h.settle(tester, rounds: 6);
    expect(doc.searches, ['aaaa']);
    expect(find.text('2 matches'), findsOneWidget);

    await tester.tap(find.byKey(const Key('search.hit.1')));
    await h.settle(tester, rounds: 10);
    expect(find.byType(SearchSheet), findsNothing);
    expect((h.position!.chapter, h.position!.offset), (1, 230));
    expect(h.state!.highlightedHit, hit);

    final top = tester
        .state<ScrollReaderViewState>(find.byType(ScrollReaderView))
        .topOfViewport();
    expect(top.page, 6);
    final painter = _painterOn(tester, 6)!;
    expect(painter.boxes, hasLength(4));
    // Cropped page: glyph 30 spans y 160–165 on the page, 150–155 below the crop top.
    expect(painter.painted.first.top, closeTo(150 - 1, 0.01));
    expect(painter.painted.first.left, closeTo(20 - 1, 0.01));
    expect(_painterOn(tester, 5), isNull);

    // Paged mode paints it too.
    await h.resolve(
      tester,
      h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
    );
    await h.settle(tester, rounds: 6);
    expect(find.byType(PagedReaderView), findsOneWidget);
    expect(_painterOn(tester, 6)!.painted.first.top, closeTo(160 - 1, 0.01));
  });

  testWidgets('no matches says so', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    await _openFromSheet(tester, h, 'sheet.search');
    await tester.enterText(find.byKey(const Key('search.field')), 'zebra');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await h.settle(tester, rounds: 4);
    expect(find.text('No matches'), findsOneWidget);
  });

  testWidgets('Ctrl+F opens search', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await h.settle(tester, rounds: 4);
    expect(find.byType(SearchSheet), findsOneWidget);
  });

  testWidgets('go-to 50 % lands mid-book', (tester) async {
    final doc = FakeBookDocument(
      contentTop: 10,
      contentBottom: 510,
    ); // 12 pages
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await _openFromSheet(tester, h, 'sheet.goto');
    expect(find.byType(GoToSheet), findsOneWidget);
    expect(find.text('0 %'), findsOneWidget);
    expect(
      find.byKey(const Key('goto.page')),
      findsNothing,
    ); // reflowable: no page numbers

    final slider = find.byKey(const Key('goto.slider'));
    await tester.tapAt(tester.getCenter(slider));
    await h.settle(tester, rounds: 8);
    expect(find.byType(GoToSheet), findsNothing);
    // round(0.5 × 11) = page 6 = chapter 1, its third page.
    expect((h.position!.chapter, h.position!.offset), (1, 200));
    final top = tester
        .state<ScrollReaderViewState>(find.byType(ScrollReaderView))
        .topOfViewport();
    expect(top.page, 6);
  });

  testWidgets('a PDF goes to a page number', (tester) async {
    final doc = FakeBookDocument(
      format: BookFormat.pdf,
      chapters: 9,
      pagesPerChapter: 1,
    );
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await _openFromSheet(tester, h, 'sheet.goto');
    await tester.enterText(find.byKey(const Key('goto.page')), '7');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await h.settle(tester, rounds: 8);
    expect(h.position!.chapter, 6);
  });
}
