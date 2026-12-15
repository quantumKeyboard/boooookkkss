import 'package:boooookkkss/features/dictionary/vocab_underlines.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers at once: what is measured is the work on the UI isolate (the isolate hop is the dictionary's own latency,
/// measured against the real database in T622).
final class _Instant implements Dictionary {
  @override
  Future<Entry?> lookup(String word) async => null;

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {
    for (final w in words)
      w: {if (w.endsWith('s')) w.substring(0, w.length - 1)},
  };

  @override
  Future<void> close() async {}
}

const _vocabulary = [
  'the',
  'garden',
  'walked',
  'quietly',
  'through',
  'evening',
  'light',
  'houses',
  'running',
  'remembered',
  'small',
  'windows',
  'voices',
  'carried',
  'across',
  'river',
  'tall',
  'grass',
  'moved',
  'slowly',
  'whispers',
  'letters',
  'sister',
  'mother',
  'father',
  'morning',
  'tomorrow',
  'perhaps',
  'because',
  'although',
];

/// A page of ~300 words, one glyph per code unit, every glyph with a box.
PageText _page300() {
  final b = StringBuffer();
  for (var i = 0; i < 300; i++) {
    b.write(_vocabulary[(i * 7 + i ~/ 5) % _vocabulary.length]);
    b.write(i % 12 == 11 ? '. ' : ' ');
  }
  final s = b.toString();
  return PageText(
    glyphs: [
      for (var i = 0; i < s.length; i++)
        Glyph(
          codeUnit: s.codeUnitAt(i),
          chapter: 0,
          offset: i,
          box: s[i] == ' '
              ? Rect(
                  left: 6.0 * (i % 60),
                  top: 14.0 * (i ~/ 60),
                  right: 6.0 * (i % 60),
                  bottom: 14.0 * (i ~/ 60),
                )
              : Rect(
                  left: 6.0 * (i % 60),
                  top: 14.0 * (i ~/ 60),
                  right: 6.0 * (i % 60) + 6,
                  bottom: 14.0 * (i ~/ 60) + 14,
                ),
        ),
    ],
    imageBlocks: const [],
  );
}

double _medianMs(int runs, void Function() body) {
  final times = <int>[];
  for (var i = 0; i < runs; i++) {
    final sw = Stopwatch()..start();
    body();
    times.add(sw.elapsedMicroseconds);
  }
  times.sort();
  return times[times.length ~/ 2] / 1000;
}

void main() {
  final text = _page300();
  // 50 saved forms: 25 words of the page with their lower-case lemmas, then others that are not on it.
  final saved = <String>{
    for (final w in _vocabulary.take(25)) ...[
      w,
      w.endsWith('s') ? w.substring(0, w.length - 1) : w,
    ],
  };
  for (var i = 0; saved.length < 50; i++) {
    saved.add('absent$i');
  }

  test('a 300-word page: words, matching and lemma batch within 5 ms', () async {
    final words = pageWords(text);
    expect(words.length, greaterThan(290));

    // Warm the VM so the first measurement is not the JIT.
    for (var i = 0; i < 30; i++) {
      matchSaved(text, pageWords(text), saved, null);
    }

    // Cold: a new resolver every time, so every distinct word is asked.
    final dictionary = _Instant();
    final cold = <double>[];
    for (var i = 0; i < 15; i++) {
      final r = LemmaResolver(dictionary);
      final sw = Stopwatch()..start();
      final w = pageWords(text);
      final first = matchSaved(text, w, saved, r);
      await r.resolve(first.pending);
      final second = matchSaved(text, w, saved, r);
      sw.stop();
      expect(second.pending, isEmpty);
      expect(second.underlines, isNotEmpty);
      cold.add(sw.elapsedMicroseconds / 1000);
    }
    cold.sort();
    final coldMs = cold[cold.length ~/ 2];

    // Cached: the resolver already knows the page's words (a second look at it, or a page turn back).
    final warm = LemmaResolver(dictionary);
    final w = pageWords(text);
    await warm.resolve(matchSaved(text, w, saved, warm).pending);
    final cachedMs = _medianMs(30, () {
      final ws = pageWords(text);
      matchSaved(text, ws, saved, warm);
    });
    // And the saved set changing under a page whose words are known: matching alone.
    final rematchMs = _medianMs(30, () => matchSaved(text, w, saved, warm));

    // ignore: avoid_print
    print(
      'VOCABPERF 300-word page, ${text.glyphs.length} glyphs, ${saved.length} saved forms: '
      'cold ${coldMs.toStringAsFixed(2)} ms, cached ${cachedMs.toStringAsFixed(2)} ms, '
      'rematch ${rematchMs.toStringAsFixed(2)} ms (median, JIT test VM)',
    );
    expect(coldMs, lessThan(5));
    expect(cachedMs, lessThan(5));
    expect(rematchMs, lessThan(5));
  });
}
