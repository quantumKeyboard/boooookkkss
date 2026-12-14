import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';
import 'reader_harness.dart';

Future<Anchor> _anchorAtTop(WidgetTester tester, ReaderHarness h) async {
  final view = tester.state<ScrollReaderViewState>(
    find.byType(ScrollReaderView),
  );
  final top = view.topOfViewport();
  final state = h.container.read(readerControllerProvider(h.bookId)).value!;
  return h.resolve(tester, state.layout!.geometry.anchorAt(top.page, top.y));
}

void main() {
  testWidgets(
    'the position is saved 1 s after scrolling and restored on reopen',
    (tester) async {
      final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
      final h = ReaderHarness(doc)..closeDb = false;
      await h.pump(tester);
      await tester.drag(find.byType(ScrollReaderView), const Offset(0, -1234));
      await h.settle(tester, rounds: 30); // > 1 s of fake time
      final reported = h.position!;
      expect(reported.offset, greaterThan(0));
      final saved = await h.resolve(tester, h.db.progress.get(h.bookId));
      expect(saved!.anchor, reported);
      expect(saved.percent, greaterThan(0));

      await h.close(tester);
      final again = ReaderHarness(doc, db: h.db);
      await again.pump(tester);
      expect(again.position, reported);
      expect(
        await _anchorAtTop(tester, again),
        reported,
      ); // the same glyph is at the top
      await tester.runAsync(h.db.close);
    },
  );

  testWidgets('closing the reader saves the position at once', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc)..closeDb = false;
    await h.pump(tester);
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -800));
    await h.settle(tester, rounds: 6); // reported, not yet saved by the timer
    final reported = h.position!;
    await h.close(tester);
    final saved = await h.resolve(tester, h.db.progress.get(h.bookId));
    expect(saved?.anchor, reported);
    await tester.runAsync(h.db.close);
  });

  testWidgets('a font size change relays out and keeps the anchor at the top', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester);
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -1500));
    await h.settle(tester);
    final before = h.position!;
    final layouts = doc.layouts.length;

    final prefs = h.container
        .read(readerControllerProvider(h.bookId))
        .value!
        .prefs;
    await h.resolve(tester, h.controller.setPrefs(prefs.copyWith(sizePt: 26)));
    await h.settle(tester);
    expect(doc.layouts.length, layouts + 1);
    expect(doc.layouts.last.fontSizePt, 26);
    expect(h.position, before);
    expect(await _anchorAtTop(tester, h), before);
  });
}
