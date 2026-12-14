import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

void main() {
  testWidgets('pages are laid out at the viewport and stack with no gaps', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 500);
    final h = ReaderHarness(doc);
    await h.pump(tester);
    expect(find.byType(ScrollReaderView), findsOneWidget);
    expect(doc.layouts.last.pageWidthPt, 400);
    expect(doc.layouts.last.pageHeightPt, 600);

    final tiles = find.byType(PageTiles);
    expect(tiles, findsAtLeastNWidgets(2));
    final rects = [
      for (final e in tiles.evaluate()) tester.getRect(find.byWidget(e.widget)),
    ]..sort((a, b) => a.top.compareTo(b.top));
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].top, closeTo(rects[i - 1].bottom, 0.01));
      expect(rects[i].height, closeTo(490, 0.01)); // cropped to the content
    }
  });

  testWidgets('scrolling reports anchors further into the book', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester);
    expect((h.position!.chapter, h.position!.offset), (0, 0));

    var last = h.position!;
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ScrollReaderView), const Offset(0, -700));
      await h.settle(tester);
      final now = h.position!;
      expect(
        now.compareTo(last),
        greaterThan(0),
        reason: 'step $i: $now after $last',
      );
      last = now;
    }
    // The anchor is the first glyph line at the top of the viewport: 500 px pages, 100 glyphs of 5 px.
    final state = tester.state<ScrollReaderViewState>(
      find.byType(ScrollReaderView),
    );
    final top = state.topOfViewport();
    expect(top.page, greaterThanOrEqualTo(5));
    expect(
      (last.chapter, last.offset),
      (top.page ~/ 4, (top.page % 4) * 100 + (top.y / 5).floor()),
    );
  });

  testWidgets('a PDF shows whole pages fitted to the width', (tester) async {
    final doc = FakeBookDocument(format: BookFormat.pdf, pagesPerChapter: 1);
    final h = ReaderHarness(doc);
    await h.pump(tester);
    expect(doc.layouts, isEmpty); // fixed layout: no relayout
    final first = tester.widget<PageTiles>(find.byType(PageTiles).first);
    expect(first.scale, 1); // 400 pt page in a 400 dp viewport
    expect(first.cropBottom, 600);
  });
}
