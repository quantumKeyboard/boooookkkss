import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/reader/toc_sheet.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

Future<void> _openToc(WidgetTester tester, ReaderHarness h) async {
  await tester.tapAt(const Offset(200, 150)); // chrome + sheet
  await h.settle(tester, rounds: 2);
  await tester.tap(find.byKey(const Key('sheet.contents')));
  await h.settle(tester, rounds: 6);
}

void main() {
  test('the current entry is the last one at or before the position', () {
    Anchor a(int c, int o) => Anchor(bookId: 'b', chapter: c, offset: o);
    final items = [
      for (final (c, o) in [(0, 0), (1, 0), (1, 300), (2, 0)])
        OutlineItem(level: 0, title: '$c/$o', target: a(c, o)),
    ];
    expect(currentTocEntry(items, a(0, 5)), 0);
    expect(currentTocEntry(items, a(1, 299)), 1);
    expect(currentTocEntry(items, a(1, 300)), 2);
    expect(currentTocEntry(items, a(9, 0)), 3);
    expect(currentTocEntry(const [], a(0, 0)), isNull);
  });

  testWidgets('tapping an entry puts its anchor at the top', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await _openToc(tester, h);
    expect(find.byType(TocSheet), findsOneWidget);
    expect(find.text('Chapter 3'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const Key('toc.current'))).dy,
      closeTo(tester.getCenter(find.byKey(const Key('toc.0'))).dy - 3, 1),
    );

    await tester.tap(find.byKey(const Key('toc.2')));
    await h.settle(tester, rounds: 8);
    expect(find.byType(TocSheet), findsNothing);
    expect((h.position!.chapter, h.position!.offset), (2, 0));
    final top = tester
        .state<ScrollReaderViewState>(find.byType(ScrollReaderView))
        .topOfViewport();
    expect((top.page, top.y), (8, 0)); // chapter 2 starts on page 8
    expect(h.state!.chromeVisible, isFalse);

    // Reopened, the TOC marks chapter 3.
    await _openToc(tester, h);
    expect(
      tester.getCenter(find.byKey(const Key('toc.current'))).dy,
      closeTo(tester.getCenter(find.byKey(const Key('toc.2'))).dy, 1),
    );
  });
}
