import 'package:boooookkkss/features/annotations/annotation_verifier.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

const _text = 'hello world foo bar baz';

void main() {
  testWidgets('a range whose text moved is re-anchored by its quote; a lost '
      'one is orphaned and kept', (tester) async {
    final h = ReaderHarness(
      FakeBookDocument(
        contentTop: 10,
        contentBottom: 510,
        text: (c) => c == 0 ? _text : 'x',
      ),
    );
    await h.pump(tester, size: const Size(400, 800));
    TextRange range(int s, int e, String quote) => TextRange(
      start: Anchor(bookId: h.bookId, chapter: 0, offset: s),
      end: Anchor(bookId: h.bookId, chapter: 0, offset: e),
      quote: quote,
      prefix: 'hello ',
      suffix: ' foo',
    );
    Future<Annotation> add(AnnotationKind kind, TextRange r) async =>
        (await tester.runAsync(
          () => h.db.annotations.add(
            bookId: h.bookId,
            kind: kind,
            note: kind == AnnotationKind.note ? 'n' : null,
            range: r,
          ),
        ))!;
    // "world" stored at 0..5, as if the book changed: it is at 6..11 now.
    final moved = await add(AnnotationKind.highlight, range(0, 5, 'world'));
    final lost = await add(AnnotationKind.note, range(12, 15, 'zebra'));
    final fine = await add(AnnotationKind.highlight, range(16, 19, 'bar'));
    await h.settle(tester, rounds: 12);

    final all = (await tester.runAsync(
      () => h.db.annotations.watchBook(h.bookId).first,
    ))!;
    final byId = {for (final a in all) a.id: a};
    expect(
      (byId[moved.id]!.range.start.offset, byId[moved.id]!.range.end.offset),
      (6, 11),
    );
    expect(byId[lost.id]!.range, lost.range); // unchanged
    expect(byId[fine.id]!.updatedAt, fine.updatedAt); // not rewritten
    expect(h.container.read(orphanedAnnotationsProvider(h.bookId)), {lost.id});
  });
}
