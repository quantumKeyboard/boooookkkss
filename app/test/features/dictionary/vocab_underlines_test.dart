import 'dart:ui' as ui;

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/dictionary/underline_painter.dart';
import 'package:boooookkkss/features/dictionary/vocab_underlines.dart';
import 'package:design_system/design_system.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

// Chapter 0; glyph i is at y 5i..5i+5 on screen in scroll mode (page 0 is cropped at its content top, 10).
const _text = 'I was running and ran. Run! Rerun it.';

final class _Dict implements Dictionary {
  var lemmaCalls = 0;
  final asked = <Iterable<String>>[];

  @override
  Future<Entry?> lookup(String word) async => Entry(
    word: word,
    queried: word,
    senses: [
      Sense(
        lemma: word,
        pos: PartOfSpeech.verb,
        gloss: 'g',
        examples: const [],
        synonyms: const [],
        antonyms: const [],
      ),
    ],
  );

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async {
    lemmaCalls++;
    asked.add(words.toList());
    return {
      for (final w in words)
        w: switch (w) {
          'running' || 'ran' || 'run' => {'run'},
          _ => <String>{},
        },
    };
  }

  @override
  Future<void> close() async {}
}

PageText _page(String text, {int chapter = 0, int start = 0}) => PageText(
  glyphs: [
    for (var i = 0; i < text.length; i++)
      Glyph(
        codeUnit: text.codeUnitAt(i),
        chapter: chapter,
        offset: start + i,
        box: text[i] == ' '
            ? Rect(left: 0, top: 5.0 * i, right: 0, bottom: 5.0 * i)
            : Rect(left: 20, top: 5.0 * i, right: 30, bottom: 5.0 * i + 5),
      ),
  ],
  imageBlocks: const [],
);

List<String> _spelled(String chapterText, Iterable<VocabUnderline> us) => [
  for (final u in us) chapterText.substring(u.start, u.end),
];

void main() {
  group('pageWords', () {
    test('words with their anchored offsets, apostrophes kept inside', () {
      final w = pageWords(_page("Don't stop. Well-known"));
      expect([for (final x in w) x.lower], ["don't", 'stop', 'well-known']);
      expect((w[1].start, w[1].end), (6, 10));
    });

    test('a gap in the text splits words', () {
      final text = PageText(
        glyphs: [..._page('ab').glyphs, ..._page('cd', start: 5).glyphs],
        imageBlocks: const [],
      );
      expect([for (final x in pageWords(text)) x.lower], ['ab', 'cd']);
    });

    test('a chapter change splits words, offsets are the glyphs', () {
      final text = PageText(
        glyphs: [
          ..._page('ab', chapter: 0, start: 10).glyphs,
          ..._page('cd', chapter: 1, start: 11).glyphs,
        ],
        imageBlocks: const [],
      );
      final w = pageWords(text);
      expect(
        [for (final x in w) (x.chapter, x.start, x.end)],
        [(0, 10, 12), (1, 11, 13)],
      );
    });

    test('curly apostrophes are made straight, case is folded', () {
      expect(pageWords(_page('Don’t'))[0].lower, "don't");
    });
  });

  group('matchSaved', () {
    final text = _page(_text);
    final words = pageWords(text);

    test('exact forms need no dictionary', () {
      final m = matchSaved(text, words, {'running', 'run'}, null);
      expect(_spelled(_text, m.underlines), ['running', 'Run']);
      expect(m.pending, isEmpty);
    });

    test('nothing saved, nothing underlined', () {
      expect(matchSaved(text, words, {}, null).underlines, isEmpty);
    });

    test('lemmas are pending until resolved, then match', () async {
      final r = LemmaResolver(_Dict());
      final first = matchSaved(text, words, {'run'}, r);
      expect(_spelled(_text, first.underlines), ['Run']);
      expect(first.pending, containsAll(['running', 'ran', 'was', 'rerun']));
      await r.resolve(first.pending);
      final second = matchSaved(text, words, {'run'}, r);
      expect(_spelled(_text, second.underlines), ['running', 'ran', 'Run']);
      expect(second.pending, isEmpty);
    });

    test('rects are line rectangles in page points', () {
      final m = matchSaved(text, words, {'ran'}, null);
      final r = m.underlines.single.rects;
      expect(
        r,
        hasLength(3),
      ); // one per glyph row: each glyph is its own line here
      expect(r.first.left, 20);
    });
  });

  group('LemmaResolver', () {
    test('asks once for words it has not seen', () async {
      final d = _Dict();
      final r = LemmaResolver(d);
      await r.resolve(['running', 'ran']);
      await r.resolve(['ran', 'run']);
      await r.resolve(['ran']);
      expect(d.lemmaCalls, 2);
      expect(d.asked[1], ['run']);
      expect(r.lemmasOf('ran'), {'run'});
      expect(r.lemmasOf('zzz'), isNull);
    });

    test('a failing dictionary leaves the exact forms working', () async {
      final r = LemmaResolver(_Failing());
      await r.resolve(['x']);
      expect(r.lemmasOf('x'), isNull);
    });
  });

  group('UnderlinePainter', () {
    test('dots sit along the word bottom, 3 dp apart, scaled', () {
      final dots = UnderlinePainter.dotsFor(
        const ui.Rect.fromLTWH(10, 100, 30, 12),
        100,
        2,
      );
      expect(dots.first.dx, 20 + 0.75);
      expect(dots[1].dx - dots.first.dx, 3);
      expect(dots.first.dy, (112 - 100) * 2 - 1.5);
      expect(dots.last.dx, lessThanOrEqualTo(80));
    });
  });

  group('in the reader', () {
    Future<ReaderHarness> open(
      WidgetTester tester, {
      List<String> saved = const [],
      bool withDictionary = true,
      FakeBookDocument? doc,
      ReaderHarness? like,
    }) async {
      final d =
          doc ??
          FakeBookDocument(
            contentTop: 10,
            contentBottom: 510,
            text: (c) => c == 0 ? _text : 'x',
          );
      final h =
          like == null
                ? ReaderHarness(d)
                : ReaderHarness(d, db: like.db, hash: 'other')
            ..closeDb = like == null;
      final overrides = <Override>[
        dictionaryProvider.overrideWith(
          (ref) async => withDictionary ? _Dict() : null,
        ),
        dictionaryStatusProvider.overrideWith(
          (ref) => Stream.value(
            withDictionary
                ? const Ready('/db', bundled: false)
                : const NotInstalled(),
          ),
        ),
        dictionaryInstallProvider.overrideWithValue(() async {}),
      ];
      await h.pump(tester, size: const Size(400, 800), overrides: overrides);
      for (final w in saved) {
        await tester.runAsync(
          () => h.db.vocab.add(word: w, lemma: w == 'running' ? 'run' : w),
        );
      }
      await h.settle(tester, rounds: 6);
      return h;
    }

    UnderlinePainter? underlinesOn(WidgetTester tester, int page) {
      final f = find.byKey(ValueKey('vocab-$page'));
      if (f.evaluate().isEmpty) return null;
      return tester.widget<CustomPaint>(f).painter! as UnderlinePainter;
    }

    testWidgets('saved "run" underlines running, ran and Run, in the accent', (
      tester,
    ) async {
      final h = await open(tester, saved: ['running']);
      final p = underlinesOn(tester, 0)!;
      expect(_spelled(_text, p.underlines), ['running', 'ran', 'Run']);
      expect(p.color, ReaderThemes.ink.accent);
      expect(p.dots, isNotEmpty);
      expect(h.state, isNotNull);
    });

    testWidgets('nothing saved: nothing drawn', (tester) async {
      await open(tester);
      expect(underlinesOn(tester, 0), isNull);
    });

    testWidgets('without the dictionary only exact forms match', (
      tester,
    ) async {
      await open(tester, saved: ['running'], withDictionary: false);
      final p = underlinesOn(tester, 0)!;
      // 'running' and the lemma 'run' are both saved forms: Run matches too, ran does not.
      expect(_spelled(_text, p.underlines), ['running', 'Run']);
    });

    testWidgets('removing the card removes the underline', (tester) async {
      final h = await open(tester, saved: ['running']);
      expect(underlinesOn(tester, 0), isNotNull);
      final cards = await tester.runAsync(() => h.db.vocab.watchAll().first);
      await tester.runAsync(() => h.db.vocab.delete(cards!.single.id));
      await h.settle(tester, rounds: 6);
      expect(underlinesOn(tester, 0), isNull);
    });

    testWidgets('the same word is underlined in a second book', (tester) async {
      final a = await open(tester, saved: ['running']);
      expect(underlinesOn(tester, 0), isNotNull);
      await a.close(tester);
      final b = await open(tester, like: a);
      expect(b.bookId, isNot(a.bookId));
      final p = underlinesOn(tester, 0)!;
      expect(_spelled(_text, p.underlines), ['running', 'ran', 'Run']);
    });

    testWidgets('a tap on an underlined word opens its popup', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final h = await open(tester, saved: ['running']);
      final i = _text.indexOf('ran.') + 1;
      await tester.tapAt(Offset(22, 5.0 * i + 2.5));
      await h.settle(tester, rounds: 4);
      expect(find.byKey(const Key('lookup.popover')), findsOneWidget);
      expect(find.byKey(const Key('lookup.word')), findsOneWidget);
    });

    testWidgets('after a relayout (size, margins, theme) it still spells the '
        'word, on an EPUB, a PDF and a one-chapter book', (tester) async {
      for (final doc in [
        FakeBookDocument(
          contentTop: 10,
          contentBottom: 510,
          text: (c) => c == 0 ? _text : 'x',
        ),
        FakeBookDocument(
          format: BookFormat.pdf,
          contentTop: 10,
          contentBottom: 510,
          text: (c) => c == 0 ? _text : 'x',
        ),
        FakeBookDocument(
          chapters: 1,
          contentTop: 10,
          contentBottom: 510,
          text: (c) => c == 0 ? _text : 'x',
        ),
      ]) {
        final h = await open(tester, saved: ['running'], doc: doc);
        for (final (size, margin, theme) in [
          (14.0, 16.0, ReaderThemes.paper.id),
          (22.0, 44.0, ReaderThemes.moss.id),
          (30.0, 28.0, ReaderThemes.oled.id),
        ]) {
          await h.resolve(
            tester,
            h.controller.setPrefs(
              h.state!.prefs.copyWith(
                sizePt: size,
                marginPt: margin,
                themeId: theme,
              ),
            ),
          );
          await h.settle(tester, rounds: 6);
          final p = underlinesOn(tester, 0);
          expect(p, isNotNull, reason: '${doc.format} at $size/$margin/$theme');
          expect(_spelled(_text, p!.underlines), ['running', 'ran', 'Run']);
          expect(
            p.color,
            ReaderThemes.all.firstWhere((t) => t.id == theme).accent,
          );
        }
        await h.close(tester);
      }
    });
  });
}

final class _Failing implements Dictionary {
  @override
  Future<Entry?> lookup(String word) async => null;

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async =>
      throw StateError('closed');

  @override
  Future<void> close() async {}
}
