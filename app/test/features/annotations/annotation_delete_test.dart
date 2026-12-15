import 'package:boooookkkss/features/annotations/annotations_sheet.dart';
import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

Future<Annotation> _add(
  WidgetTester tester,
  ReaderHarness h,
  AnnotationKind kind,
  int chapter,
  int start,
  int end, {
  String quote = 'quoted text',
}) async => (await tester.runAsync(
  () => h.db.annotations.add(
    bookId: h.bookId,
    kind: kind,
    color: HighlightColor.pink,
    range: TextRange(
      start: Anchor(bookId: h.bookId, chapter: chapter, offset: start),
      end: Anchor(bookId: h.bookId, chapter: chapter, offset: end),
      quote: quote,
    ),
  ),
))!;

Future<void> _openNotes(WidgetTester tester, ReaderHarness h) async {
  await tester.tapAt(const Offset(200, 150)); // chrome + sheet
  await h.settle(tester, rounds: 3);
  await tester.tap(find.byKey(const Key('sheet.annotations')));
  await h.settle(tester, rounds: 8);
}

Future<List<Annotation>> _live(WidgetTester tester, ReaderHarness h) async =>
    (await tester.runAsync(() => h.db.annotations.watchBook(h.bookId).first))!;

void main() {
  testWidgets('delete in the Notes sheet hides the row, Undo brings it back', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final a = await _add(tester, h, AnnotationKind.highlight, 0, 3, 6);
    final b = await _add(tester, h, AnnotationKind.highlight, 1, 3, 6);
    await h.settle(tester, rounds: 4);
    await _openNotes(tester, h);
    expect(find.byKey(Key('ann.row.${a.id}')), findsOneWidget);

    await tester.tap(find.byKey(Key('ann.delete.${a.id}')));
    await h.settle(tester, rounds: 4);
    expect(find.byKey(Key('ann.row.${a.id}')), findsNothing);
    expect(find.byKey(Key('ann.row.${b.id}')), findsOneWidget);
    expect(find.byKey(const Key('undo.banner')), findsOneWidget);
    expect((await _live(tester, h)).length, 2, reason: 'not written yet');

    await tester.tap(find.byKey(const Key('undo.banner.undo')));
    await h.settle(tester, rounds: 4);
    expect(find.byKey(Key('ann.row.${a.id}')), findsOneWidget);
    expect(find.byKey(const Key('undo.banner')), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    expect((await _live(tester, h)).length, 2, reason: 'undo wrote nothing');
    await h.settle(tester, rounds: 30);
  });

  testWidgets('after the window the highlight is a tombstone', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final a = await _add(tester, h, AnnotationKind.highlight, 0, 3, 6);
    await h.settle(tester, rounds: 4);
    await _openNotes(tester, h);
    await tester.tap(find.byKey(Key('ann.delete.${a.id}')));
    await h.settle(tester, rounds: 2);
    await tester.pump(const Duration(seconds: 6));
    await h.settle(tester, rounds: 6);
    expect(await _live(tester, h), isEmpty);
    expect(find.byKey(Key('ann.row.${a.id}')), findsNothing);
    expect(find.byKey(const Key('ann.empty')), findsOneWidget);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('Delete all asks first and deletes everything', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    await _add(tester, h, AnnotationKind.highlight, 0, 3, 6);
    await _add(tester, h, AnnotationKind.note, 1, 3, 6);
    await _add(tester, h, AnnotationKind.bookmark, 2, 0, 0);
    await h.settle(tester, rounds: 4);
    await _openNotes(tester, h);

    await tester.ensureVisible(find.byKey(const Key('ann.deleteAll')));
    await tester.tap(find.byKey(const Key('ann.deleteAll')));
    await h.settle(tester, rounds: 6);
    expect(
      find.text('Delete all 3 highlights, notes and bookmarks?'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirm.cancel')));
    await h.settle(tester, rounds: 6);
    expect((await _live(tester, h)).length, 3, reason: 'cancel keeps them');

    await tester.tap(find.byKey(const Key('ann.deleteAll')));
    await h.settle(tester, rounds: 6);
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await h.settle(tester, rounds: 8);
    expect(await _live(tester, h), isEmpty);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('a bookmark removed from the sheet action can be undone', (
    tester,
  ) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    final mark = await _add(tester, h, AnnotationKind.bookmark, 0, 0, 0);
    await h.settle(tester, rounds: 4);
    await tester.tapAt(const Offset(200, 150));
    await h.settle(tester, rounds: 4);
    expect(find.text('Remove bookmark'), findsOneWidget);
    await tester.tap(find.byKey(const Key('sheet.bookmark')));
    await h.settle(tester, rounds: 6);
    expect(find.text('Bookmark removed'), findsOneWidget);
    expect(h.container.read(pendingDeletesProvider), {mark.id});
    await tester.tap(find.text('Undo'));
    await h.settle(tester, rounds: 4);
    expect(h.container.read(pendingDeletesProvider), isEmpty);
    expect((await _live(tester, h)).length, 1);
    await h.settle(tester, rounds: 30);
  });

  testWidgets('the sheet without a delete callback shows no trash', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: AnnotationsSheet(
              theme: chromeSheetTheme,
              annotations: const [],
              outline: const [],
              fixedLayout: false,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('ann.deleteAll')), findsNothing);
  });
}
