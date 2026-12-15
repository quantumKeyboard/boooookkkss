import 'package:boooookkkss/features/annotations/selection.dart';
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';
import 'highlight_paint_test.dart' show painterOn;

// Fake page 0 in scroll mode: glyph i of chapter 0 on screen at x 20–30, y 5i..5i+5.
const _text = 'hello world foo bar baz';

Offset _glyph(int i, {double x = 22}) => Offset(x, 5.0 * i + 2.5);

Future<ReaderHarness> _open(WidgetTester tester) async {
  final h = ReaderHarness(
    FakeBookDocument(
      contentTop: 10,
      contentBottom: 510,
      text: (c) => c == 0 ? _text : 'x',
    ),
  );
  await h.pump(tester, size: const Size(400, 800));
  return h;
}

Future<void> _select(WidgetTester tester, ReaderHarness h, int a, int b) async {
  final from = _glyph(a), to = _glyph(b, x: 28);
  final g = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  await h.settle(tester, rounds: 2);
  for (var i = 1; i <= 4; i++) {
    await g.moveTo(Offset.lerp(from, to, i / 4)!);
    await h.settle(tester, rounds: 1);
  }
  await g.up();
  await h.settle(tester, rounds: 3);
}

Future<List<Annotation>> _stored(WidgetTester tester, ReaderHarness h) async =>
    (await tester.runAsync(() => h.db.annotations.watchBook(h.bookId).first))!;

void main() {
  testWidgets('select → a colour stores a highlight with its context', (
    tester,
  ) async {
    final h = await _open(tester);
    await _select(tester, h, 6, 10); // "world"
    expect(find.byKey(const Key('selection.toolbar')), findsOneWidget);
    expect(find.byKey(const Key('toolbar.delete')), findsNothing);

    await tester.tap(find.byKey(const Key('toolbar.color.blue')));
    await h.settle(tester, rounds: 8);
    final a = (await _stored(tester, h)).single;
    expect(a.kind, AnnotationKind.highlight);
    expect(a.color, HighlightColor.blue);
    expect((a.range.start.offset, a.range.end.offset), (6, 11));
    expect(a.range.quote, 'world');
    expect(a.range.prefix, 'hello ');
    expect(a.range.suffix, startsWith(' foo bar baz'));
    expect(a.range.suffix, hasLength(contextLength));
    expect(h.container.read(readerSelectionProvider(h.bookId)), isNull);
    expect(find.byKey(const Key('selection.toolbar')), findsNothing);
    expect(painterOn(tester, 0)!.painted[a.id], hasLength(5));
  });

  testWidgets('tap a highlight → recolour; tap again → delete', (tester) async {
    final h = await _open(tester);
    await _select(tester, h, 6, 10);
    await tester.tap(find.byKey(const Key('toolbar.color.yellow')));
    await h.settle(tester, rounds: 8);

    await tester.tapAt(_glyph(8, x: 25));
    await h.settle(tester, rounds: 3);
    final sel = h.container.read(readerSelectionProvider(h.bookId))!;
    expect(sel.annotationId, isNotNull);
    expect(find.byKey(const Key('toolbar.delete')), findsOneWidget);
    // The page did not turn and the chrome did not show.
    expect(h.position!.offset, 0);
    expect(h.state!.chromeVisible, isFalse);

    await tester.tap(find.byKey(const Key('toolbar.color.green')));
    await h.settle(tester, rounds: 8);
    final a = (await _stored(tester, h)).single;
    expect(a.color, HighlightColor.green);
    expect(a.id, sel.annotationId);

    await tester.tapAt(_glyph(8, x: 25));
    await h.settle(tester, rounds: 3);
    await tester.tap(find.byKey(const Key('toolbar.delete')));
    await h.settle(tester, rounds: 8);
    await tester.pump(const Duration(seconds: 6)); // the undo window ends
    await h.settle(tester, rounds: 8);
    expect(await _stored(tester, h), isEmpty);
    expect(painterOn(tester, 0), isNull);
  });

  testWidgets('Copy puts the selected chapter text on the clipboard', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final h = await _open(tester);
    await _select(tester, h, 0, 10);
    await tester.tap(find.byKey(const Key('toolbar.copy')));
    await h.settle(tester, rounds: 6);
    expect(copied, 'hello world');
    expect(h.container.read(readerSelectionProvider(h.bookId)), isNull);
  });
}
