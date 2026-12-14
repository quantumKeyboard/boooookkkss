import 'package:boooookkkss/features/annotations/annotations_sheet.dart';
import 'package:domain/domain.dart';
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
    note: kind == AnnotationKind.note ? 'my note' : null,
    color: HighlightColor.pink,
    range: TextRange(
      start: Anchor(bookId: h.bookId, chapter: chapter, offset: start),
      end: Anchor(bookId: h.bookId, chapter: chapter, offset: end),
      quote: quote,
    ),
  ),
))!;

void main() {
  testWidgets('Notes in the reader sheet lists highlights, notes and bookmarks '
      'in reading order; chips filter; a tap goes there', (tester) async {
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    await h.pump(tester, size: const Size(400, 800));
    final mark = await _add(tester, h, AnnotationKind.bookmark, 2, 0, 0);
    final note = await _add(tester, h, AnnotationKind.note, 1, 230, 234);
    final hl = await _add(tester, h, AnnotationKind.highlight, 0, 3, 6);
    await h.settle(tester, rounds: 4);

    await tester.tapAt(const Offset(200, 150));
    await h.settle(tester, rounds: 3);
    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await h.settle(tester, rounds: 8);
    expect(find.byType(AnnotationsSheet), findsOneWidget);
    final rows = [
      hl,
      note,
      mark,
    ].map((a) => find.byKey(Key('ann.row.${a.id}')));
    for (final r in rows) {
      expect(r, findsOneWidget);
    }
    // Reading order.
    final ys = [for (final r in rows) tester.getTopLeft(r).dy];
    expect(ys, orderedEquals([...ys]..sort()));
    // Location labels come from the outline (the fake's "Chapter N").
    expect(find.text('Chapter 2'), findsOneWidget);
    expect(find.text('Bookmark · Chapter 3'), findsOneWidget);
    expect(find.text('my note'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('ann.filter.notes')));
    await tester.tap(find.byKey(const Key('ann.filter.notes')));
    await h.settle(tester, rounds: 2);
    expect(rows.elementAt(0), findsNothing);
    expect(rows.elementAt(2), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('ann.filter.bookmarks')));
    await tester.tap(find.byKey(const Key('ann.filter.bookmarks')));
    await h.settle(tester, rounds: 2);
    expect(rows.elementAt(2), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('ann.filter.all')));
    await tester.tap(find.byKey(const Key('ann.filter.all')));
    await h.settle(tester, rounds: 2);

    await tester.tap(rows.elementAt(1));
    await h.settle(tester, rounds: 10);
    expect(find.byType(AnnotationsSheet), findsNothing);
    expect((h.position!.chapter, h.position!.offset), (1, 230));
  });

  testWidgets('an empty book says how to start', (tester) async {
    final h = ReaderHarness(FakeBookDocument());
    await h.pump(tester, size: const Size(400, 800));
    await tester.tapAt(const Offset(200, 150));
    await h.settle(tester, rounds: 3);
    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await h.settle(tester, rounds: 6);
    expect(find.byKey(const Key('ann.empty')), findsOneWidget);
  });
}
