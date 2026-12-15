import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

Future<List<Annotation>> _stored(WidgetTester tester, ReaderHarness h) async =>
    (await tester.runAsync(() => h.db.annotations.watchBook(h.bookId).first))!;

Future<void> _openSheet(WidgetTester tester, ReaderHarness h) async {
  await tester.tapAt(const Offset(200, 150));
  await h.settle(tester, rounds: 4);
}

void main() {
  testWidgets('Bookmark in the sheet adds one at the top of the screen; the '
      'page shows a mark; Remove bookmark takes it away', (tester) async {
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(tester, size: const Size(400, 800));
    // Start on chapter 1's second page (page 5).
    h.controller.goTo(Anchor(bookId: h.bookId, chapter: 1, offset: 100));
    await h.settle(tester, rounds: 8);

    await _openSheet(tester, h);
    expect(find.text('Bookmark'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet.bookmark')));
    await h.settle(tester, rounds: 8);
    final b = (await _stored(tester, h)).single;
    expect(b.kind, AnnotationKind.bookmark);
    expect(b.isPoint, isTrue);
    expect((b.range.start.chapter, b.range.start.offset), (1, 100));
    expect(b.range.quote, 'a' * pointQuoteLength);
    expect(find.byKey(const ValueKey('bookmark-mark-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('bookmark-mark-4')), findsNothing);
    final mark = tester.widget<CustomPaint>(
      find.byKey(const ValueKey('bookmark-mark-5')),
    );
    final painter = mark.painter! as OrnamentIconPainter;
    expect(painter.icon, OrnamentIcon.bookmark);
    expect(painter.strokeWidth, 1.5);
    expect(find.text('Remove bookmark'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sheet.bookmark')));
    await h.settle(tester, rounds: 8);
    // Hidden at once, written when the undo window ends (T723/T724).
    expect(find.byKey(const ValueKey('bookmark-mark-5')), findsNothing);
    await tester.pump(const Duration(seconds: 6));
    await h.settle(tester, rounds: 8);
    expect(await _stored(tester, h), isEmpty);
    expect(find.text('Bookmark'), findsOneWidget);
  });

  testWidgets('Ctrl+D toggles a bookmark', (tester) async {
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(tester, size: const Size(400, 800));
    Future<void> ctrlD() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await h.settle(tester, rounds: 8);
    }

    await ctrlD();
    expect((await _stored(tester, h)).single.kind, AnnotationKind.bookmark);
    expect(find.byKey(const ValueKey('bookmark-mark-0')), findsOneWidget);
    await ctrlD();
    expect(find.byKey(const ValueKey('bookmark-mark-0')), findsNothing);
    await tester.pump(const Duration(seconds: 6)); // the undo window
    await h.settle(tester, rounds: 8);
    expect(await _stored(tester, h), isEmpty);
  });
}
