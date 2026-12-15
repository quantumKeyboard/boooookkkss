import 'package:boooookkkss/features/annotations/selection.dart';
import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/vocab_providers.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

// Glyph i of chapter 0 sits at y 5i..5i+5 on screen (scroll mode), x 20-30.
const _text = 'hello world foo bar baz';

final class _Dict implements Dictionary {
  final asked = <String>[];

  @override
  Future<Entry?> lookup(String word) async {
    asked.add(word);
    return Entry(
      word: word,
      queried: word,
      senses: [
        Sense(
          lemma: word,
          pos: PartOfSpeech.noun,
          gloss: 'meaning of $word',
          examples: const [],
          synonyms: const [],
          antonyms: const [],
        ),
      ],
    );
  }

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<void> close() async {}
}

Offset _glyph(int i, {double x = 22, double top = 0}) =>
    Offset(x, top + 5.0 * i + 2.5);

FakeBookDocument _doc([String text = _text]) => FakeBookDocument(
  contentTop: 10,
  contentBottom: 510,
  text: (c) => c == 0 ? text : 'x',
);

ReaderSelection? _sel(ReaderHarness h) =>
    h.container.read(readerSelectionProvider(h.bookId));

void main() {
  late _Dict dict;

  List<Override> overrides() => [
    bookVocabProvider.overrideWith((ref, id) => Stream.value(const [])),
    dictionaryProvider.overrideWith((ref) async => dict),
    dictionaryStatusProvider.overrideWith(
      (ref) => Stream.value(const Ready('/db', bundled: false)),
    ),
    dictionaryInstallProvider.overrideWithValue(() async {}),
  ];

  setUp(() => dict = _Dict());

  Future<ReaderHarness> open(
    WidgetTester tester, {
    String text = _text,
    bool paged = false,
  }) async {
    final h = ReaderHarness(_doc(text));
    await h.pump(tester, size: const Size(400, 800), overrides: overrides());
    if (paged) {
      await h.resolve(
        tester,
        h.controller.setPrefs(h.state!.prefs.copyWith(mode: ReadingMode.paged)),
      );
      await h.settle(tester, rounds: 6);
    }
    return h;
  }

  /// A mouse click at [at], stamped [at] milliseconds into the test (pointer events carry their own clock).
  Future<void> click(
    WidgetTester tester,
    ReaderHarness h,
    Offset at, {
    int ms = 0,
  }) async {
    final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await g.down(at, timeStamp: Duration(milliseconds: ms));
    await g.up(timeStamp: Duration(milliseconds: ms + 20));
    await h.settle(tester, rounds: 1);
  }

  group('double-click', () {
    testWidgets('on desktop opens a popover for the word', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester);
      await click(tester, h, _glyph(7));
      await click(tester, h, _glyph(7));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.popover')), findsOneWidget);
      expect(find.text('meaning of world'), findsOneWidget);
      expect(dict.asked, ['world']);
      // The word stays selected while the popup is open.
      expect((_sel(h)!.start.offset, _sel(h)!.end.offset), (6, 11));
      // Only the meaning is on screen: no colours / Note / Copy menu beside it.
      expect(find.byKey(const Key('selection.toolbar')), findsNothing);
      expect(find.byKey(const Key('toolbar.lookup')), findsNothing);
    });

    testWidgets('closing the popup clears the selection', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester);
      await click(tester, h, _glyph(7));
      await click(tester, h, _glyph(7));
      await h.settle(tester, rounds: 4);
      await tester.tapAt(const Offset(390, 790));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
      expect(_sel(h), isNull);
    });

    testWidgets('on a phone-sized Android window opens the sheet', (
      tester,
    ) async {
      final h = await open(tester);
      await click(tester, h, _glyph(1));
      await click(tester, h, _glyph(1));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.sheet')), findsOneWidget);
      expect(dict.asked, ['hello']);
    });

    testWidgets('works in paged mode', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester, paged: true);
      // Paged pages are not cropped: glyph i at y 10 + 5i.
      await click(tester, h, _glyph(13, top: 10)); // "foo"
      await click(tester, h, _glyph(13, top: 10));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.popover')), findsOneWidget);
      expect(dict.asked, ['foo']);
    });

    testWidgets('a click, then a drag, does not open it', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester);
      await click(tester, h, _glyph(7));
      final g = await tester.startGesture(
        _glyph(7),
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 1; i <= 4; i++) {
        await g.moveTo(_glyph(7 + 2 * i, x: 22 + 20.0 * i));
        await h.settle(tester, rounds: 1);
      }
      await g.up();
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
      expect(dict.asked, isEmpty);
      expect(_sel(h), isNotNull); // the drag selected text as before
    });

    testWidgets('two clicks too far apart, or too slow, do not', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester);
      await click(tester, h, _glyph(7), ms: 0);
      await click(tester, h, _glyph(14), ms: 100); // too far
      await click(tester, h, _glyph(7), ms: 5000);
      await click(tester, h, _glyph(7), ms: 9000); // too slow
      await h.settle(tester, rounds: 3);
      expect(find.byKey(const Key('lookup.popover')), findsNothing);
      expect(dict.asked, isEmpty);
    });

    testWidgets('a touch double-tap does not (touch uses the toolbar)', (
      tester,
    ) async {
      final h = await open(tester);
      await tester.tapAt(_glyph(7));
      await tester.tapAt(_glyph(7));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.sheet')), findsNothing);
    });

    testWidgets('a single click is not delayed', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester);
      expect(h.state!.chromeVisible, isFalse);
      final g = await tester.startGesture(
        const Offset(200, 400),
        kind: PointerDeviceKind.mouse,
      );
      await g.up();
      await tester.pump(); // one frame, no waiting for a double-click window
      expect(h.state!.chromeVisible, isTrue);
    });
  });

  group('toolbar Look up', () {
    Future<void> longPress(
      WidgetTester tester,
      ReaderHarness h,
      int glyph,
    ) async {
      await tester.longPressAt(_glyph(glyph));
      await h.settle(tester, rounds: 4);
    }

    testWidgets('after Copy, for one word; it opens the popup', (tester) async {
      final h = await open(tester);
      await longPress(tester, h, 7);
      final lookup = find.byKey(const Key('toolbar.lookup'));
      expect(lookup, findsOneWidget);
      // After Copy in reading order (the bar wraps on a narrow window).
      final copy = tester.getTopLeft(find.byKey(const Key('toolbar.copy')));
      final at = tester.getTopLeft(lookup);
      expect(at.dy > copy.dy || (at.dy == copy.dy && at.dx > copy.dx), isTrue);
      await tester.tap(lookup);
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.sheet')), findsOneWidget);
      expect(dict.asked, ['world']);
    });

    testWidgets('hidden for more than one word', (tester) async {
      final h = await open(tester);
      await longPress(tester, h, 7);
      h.container
          .read(readerSelectionProvider(h.bookId).notifier)
          .set(
            ReaderSelection(
              start: _sel(h)!.start,
              end: Anchor(bookId: h.bookId, chapter: 0, offset: 15),
              touch: true,
            ),
          );
      await h.settle(tester, rounds: 3);
      expect(find.byKey(const Key('selection.toolbar')), findsOneWidget);
      expect(find.byKey(const Key('toolbar.lookup')), findsNothing);
    });

    testWidgets('hidden for a word over 40 letters, shown at 40', (
      tester,
    ) async {
      final long = 'a' * 41;
      final h = await open(tester, text: '$long b');
      await longPress(tester, h, 5);
      expect(find.byKey(const Key('selection.toolbar')), findsOneWidget);
      expect(find.byKey(const Key('toolbar.lookup')), findsNothing);
    });

    testWidgets('shown for a word of exactly 40 letters', (tester) async {
      final h = await open(tester, text: '${'a' * 40} b');
      await longPress(tester, h, 5);
      expect(find.byKey(const Key('toolbar.lookup')), findsOneWidget);
    });

    testWidgets('works in paged mode', (tester) async {
      final h = await open(tester, paged: true);
      await tester.longPressAt(_glyph(13, top: 10));
      await h.settle(tester, rounds: 4);
      await tester.tap(find.byKey(const Key('toolbar.lookup')));
      await h.settle(tester, rounds: 4);
      expect(dict.asked, ['foo']);
    });
  });
}
