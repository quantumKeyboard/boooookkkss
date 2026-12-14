import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';
import 'highlight_paint_test.dart' show painterOn;

const _text = 'hello world foo bar baz';

Offset _glyph(int i, {double x = 22}) => Offset(x, 5.0 * i + 2.5);

FakeBookDocument _doc() => FakeBookDocument(
  contentTop: 10,
  contentBottom: 510,
  text: (c) => c == 0 ? _text : 'x',
);

Future<List<Annotation>> _stored(WidgetTester tester, ReaderHarness h) async =>
    (await tester.runAsync(() => h.db.annotations.watchBook(h.bookId).first))!;

Future<void> _saveNote(
  WidgetTester tester,
  ReaderHarness h,
  String text,
) async {
  await tester.tap(find.byKey(const Key('toolbar.note')));
  await h.settle(tester, rounds: 6);
  expect(find.byKey(const Key('note.field')), findsOneWidget);
  await tester.enterText(find.byKey(const Key('note.field')), text);
  await tester.tap(find.byKey(const Key('note.save')));
  await h.settle(tester, rounds: 8);
}

void main() {
  testWidgets('add a note to a selection; it survives a reopen; edit and clear '
      'it', (tester) async {
    final doc = _doc();
    final h = ReaderHarness(doc)..closeDb = false;
    await h.pump(tester, size: const Size(400, 800));
    // Select "world" with the mouse.
    final g = await tester.startGesture(
      _glyph(6),
      kind: PointerDeviceKind.mouse,
    );
    await h.settle(tester, rounds: 2);
    for (var i = 1; i <= 4; i++) {
      await g.moveTo(Offset.lerp(_glyph(6), _glyph(10, x: 28), i / 4)!);
      await h.settle(tester, rounds: 1);
    }
    await g.up();
    await h.settle(tester, rounds: 3);

    await _saveNote(tester, h, 'a thought');
    expect(find.byKey(const Key('note.field')), findsNothing);
    final a = (await _stored(tester, h)).single;
    expect(a.kind, AnnotationKind.note);
    expect(a.note, 'a thought');
    expect(a.range.quote, 'world');
    expect(painterOn(tester, 0)!.ranges.single.marker, isNotNull);

    // Reopen the reader on the same database.
    await h.close(tester);
    final again = ReaderHarness(doc, db: h.db)..closeDb = false;
    await again.pump(tester, size: const Size(400, 800));
    expect(painterOn(tester, 0)!.painted[a.id], isNotNull);

    await tester.tapAt(_glyph(8, x: 25));
    await again.settle(tester, rounds: 3);
    expect(find.byKey(const Key('toolbar.noteText')), findsOneWidget);
    expect(find.text('a thought'), findsOneWidget);
    expect(find.text('Edit note'), findsOneWidget);
    await _saveNote(tester, again, 'a better thought');
    var b = (await _stored(tester, again)).single;
    expect(
      (b.id, b.note, b.kind),
      (a.id, 'a better thought', AnnotationKind.note),
    );

    // Clearing the note leaves a plain highlight.
    await tester.tapAt(_glyph(8, x: 25));
    await again.settle(tester, rounds: 3);
    await _saveNote(tester, again, '   ');
    b = (await _stored(tester, again)).single;
    expect((b.note, b.kind), (null, AnnotationKind.highlight));
    expect(painterOn(tester, 0)!.ranges.single.marker, isNull);

    // Cancel changes nothing.
    await tester.tapAt(_glyph(8, x: 25));
    await again.settle(tester, rounds: 3);
    await tester.tap(find.byKey(const Key('toolbar.note')));
    await again.settle(tester, rounds: 6);
    await tester.tap(find.byKey(const Key('note.cancel')));
    await again.settle(tester, rounds: 6);
    expect(
      (await _stored(tester, again)).single.kind,
      AnnotationKind.highlight,
    );
    await tester.runAsync(h.db.close);
  });
}
