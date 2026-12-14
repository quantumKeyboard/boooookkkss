// T315: the table of contents on a real book (Pride and Prejudice): the outline's time, and a tap jumps to the
// entry's anchor. Run: `flutter test integration_test/toc_test.dart -d windows`.
import 'dart:io';

import 'package:boooookkkss/features/reader/hit_highlight.dart';
import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_controller.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/features/reader/toc_sheet.dart';
import 'package:boooookkkss/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart' show relaxRootFfiBudget;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets(
    'P&P: the outline loads quickly and an entry jumps to its anchor',
    (tester) async {
      final fixture =
          '${Directory.current.parent.path}/fixtures/pride-and-prejudice.epub';
      final dir = Directory.systemTemp.createTempSync('bk_toc_');
      await tester.pumpWidget(
        BoooookkkssApp(
          overrides: [
            appSupportDirProvider.overrideWith((ref) async => dir.path),
            pickBookFileProvider.overrideWithValue(() async => fixture),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
      await _pumpUntil(tester, find.byType(PageTiles));
      await _settle(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(ReaderScreen)),
      );
      final bookId = tester
          .widget<ReaderScreen>(find.byType(ReaderScreen))
          .bookId;
      final state = container.read(readerControllerProvider(bookId)).value!;
      final watch = Stopwatch()..start();
      final items = await state.doc.outline(bookId: bookId);
      watch.stop();
      // ignore: avoid_print
      print(
        'TIMING outline: ${items.length} entries in ${watch.elapsedMilliseconds} ms',
      );
      expect(items.length, greaterThan(20));

      await tester.tapAt(tester.getCenter(find.byType(ReaderScreen)));
      await _settle(tester);
      await tester.tap(find.byKey(const Key('sheet.contents')));
      await _pumpUntil(tester, find.byType(TocSheet));
      await _settle(tester);
      final entry = find.byKey(const Key('toc.12'));
      await tester.scrollUntilVisible(
        entry,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      final target = items[12].target;
      await tester.tap(entry);
      await _settle(tester);
      final now = container.read(readerControllerProvider(bookId)).value!;
      expect(now.position, target);
      // ignore: avoid_print
      print('TOC jump to ${items[12].title} → $target');

      // T316: search the real book, jump to a hit, and its glyph boxes are painted.
      final controller = container.read(
        readerControllerProvider(bookId).notifier,
      );
      final searchWatch = Stopwatch()..start();
      final hits = await controller.search('Netherfield');
      searchWatch.stop();
      // ignore: avoid_print
      print(
        'TIMING search: ${hits.length} hits in ${searchWatch.elapsedMilliseconds} ms',
      );
      expect(hits.length, greaterThan(10));
      final hit = hits[hits.length ~/ 2];
      controller.goToHit(hit);
      await _settle(tester);
      await _settle(tester);
      final after = container.read(readerControllerProvider(bookId)).value!;
      expect(after.position.chapter, hit.chapter);
      expect(after.position.offset, hit.start);
      final lit = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is HitPainter,
      );
      expect(lit, findsWidgets);
      final painter =
          tester.widget<CustomPaint>(lit.first).painter! as HitPainter;
      // One box per drawn glyph: a ligature ("fi" in Literata) draws two units as one, the second with an empty box.
      expect(
        painter.boxes.length,
        inInclusiveRange(hit.end - hit.start - 2, hit.end - hit.start),
      );
      final text = await after.doc.chapterTextRange(
        hit.chapter,
        hit.start,
        hit.end,
      );
      expect(text.toLowerCase(), 'netherfield');
    },
    skip: !Platform
        .isWindows, // fixtures only on the desktop; reader_test covers Android
  );
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(deadline)) fail('timed out waiting for $finder');
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
