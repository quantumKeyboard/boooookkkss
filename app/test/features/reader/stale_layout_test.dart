import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'reader_harness.dart';

/// After a relayout the engine answers page text only for the new layout; work started for the old one fails with
/// LR_E_RANGE. Such failures are dropped, never thrown into the app (found on the emulator, T515 gate).
void main() {
  testWidgets('showing the chrome and scrolling while page text fails throws '
      'nothing', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    doc.failPageText = true;
    // Scroll far, onto pages nobody has fetched: the position is reported 150 ms later from the page at the top.
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await h.settle(tester, rounds: 4);
    }
    expect(tester.takeException(), isNull);
    // The chrome shows: the sheet looks for a bookmark on the page at the top.
    await tester.tapAt(const Offset(200, 150));
    await h.settle(tester, rounds: 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('paged: turning pages and jumping while page text fails throws '
      'nothing', (tester) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    final h = ReaderHarness(doc);
    await h.pump(tester, size: const Size(400, 800));
    await h.resolve(
      tester,
      h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
    );
    await h.settle(tester, rounds: 4);
    doc.failPageText = true;
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await h.settle(tester, rounds: 3);
    }
    h.controller.goTo(Anchor(bookId: h.bookId, chapter: 2, offset: 150));
    await h.settle(tester, rounds: 6);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a relayout to fewer pages never builds pages of the old layout',
    (tester) async {
      final doc = FakeBookDocument(
        chapters: 5,
        pagesPerChapter: 12,
        contentTop: 10,
        contentBottom: 510,
      );
      final h = ReaderHarness(doc);
      await h.pump(tester, size: const Size(400, 800));
      // Deep in the last chapter (page 50 of 60).
      h.controller.goTo(Anchor(bookId: h.bookId, chapter: 4, offset: 200));
      await h.settle(tester, rounds: 8);
      // A smaller font: the book now has 5 × 4 = 20 pages.
      doc.pagesPerChapter = 4;
      doc.pageTextDelay = const Duration(milliseconds: 40);
      await h.resolve(
        tester,
        h.controller.setPrefs(h.state!.prefs.copyWith(sizePt: 12)),
      );
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
      await h.settle(tester, rounds: 6);
      expect(tester.takeException(), isNull);
      expect(h.state!.layout!.pageCount, 20);
    },
  );
}
