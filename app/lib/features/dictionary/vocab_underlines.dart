import 'dart:ui' as ui;

import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart' as d;

import '../annotations/line_rects.dart';

/// A word on a page: its anchored range and the glyphs it covers.
final class PageWord {
  const PageWord({
    required this.chapter,
    required this.start,
    required this.end,
    required this.lower,
    required this.first,
    required this.last,
  });

  final int chapter;
  final int start;
  final int end;

  /// The word lower-cased, with a curly apostrophe made straight.
  final String lower;

  /// Indexes of its first and last glyph in the page text.
  final int first;
  final int last;
}

/// The words of a page, from its glyph run: each run of glyphs that follow one another in one chapter is a text, and
/// [wordSpans] cuts it (so two words are never joined across a gap in the text).
List<PageWord> pageWords(d.PageText text) {
  final glyphs = text.glyphs;
  final out = <PageWord>[];
  var i = 0;
  while (i < glyphs.length) {
    var j = i + 1;
    while (j < glyphs.length &&
        glyphs[j].chapter == glyphs[i].chapter &&
        glyphs[j].offset == glyphs[j - 1].offset + 1) {
      j++;
    }
    final run = StringBuffer();
    for (var k = i; k < j; k++) {
      run.writeCharCode(glyphs[k].codeUnit);
    }
    final s = run.toString();
    for (final w in wordSpans(s)) {
      out.add(
        PageWord(
          chapter: glyphs[i].chapter,
          start: glyphs[i + w.start].offset,
          end: glyphs[i + w.end - 1].offset + 1,
          lower: s.substring(w.start, w.end).toLowerCase().replaceAll('’', "'"),
          first: i + w.start,
          last: i + w.end - 1,
        ),
      );
    }
    i = j;
  }
  return out;
}

/// The lemmas of words, asked of the dictionary in one batch and remembered for as long as this lives (the app makes
/// a new one when the dictionary changes).
final class LemmaResolver {
  LemmaResolver(this.dictionary);

  final Dictionary dictionary;
  final _cache = <String, Set<String>>{};

  /// The lemmas of [word] when already asked; null when not.
  Set<String>? lemmasOf(String word) => _cache[word];

  /// Asks for the lemmas of those of [words] not asked before, one round trip.
  Future<void> resolve(Iterable<String> words) async {
    final todo = {
      for (final w in words)
        if (!_cache.containsKey(w)) w,
    };
    if (todo.isEmpty) return;
    final Map<String, Set<String>> got;
    try {
      got = await dictionary.lemmas(todo);
    } on Object {
      return; // closed or failing: exact forms still match
    }
    for (final w in todo) {
      _cache[w] = got[w] ?? const {};
    }
  }
}

/// An underlined word: its anchored range and its line rectangles (page points).
final class VocabUnderline {
  const VocabUnderline({
    required this.chapter,
    required this.start,
    required this.end,
    required this.rects,
  });

  final int chapter;
  final int start;
  final int end;
  final List<ui.Rect> rects;

  @override
  bool operator ==(Object other) =>
      other is VocabUnderline &&
      other.chapter == chapter &&
      other.start == start &&
      other.end == end &&
      other.rects.length == rects.length &&
      [for (var i = 0; i < rects.length; i++) rects[i] == other.rects[i]]
          .every((e) => e);

  @override
  int get hashCode => Object.hash(chapter, start, end, rects.length);
}

/// What the saved words underline on a page, now: words whose lower-case form is in [saved], and words whose lemma
/// (as far as [resolver] knows it already) is. [pending] are the words whose lemmas are still to be asked: ask for them
/// with [LemmaResolver.resolve], then call this again.
({List<VocabUnderline> underlines, Set<String> pending}) matchSaved(
  d.PageText text,
  List<PageWord> words,
  Set<String> saved,
  LemmaResolver? resolver,
) {
  final glyphs = text.glyphs;
  final out = <VocabUnderline>[];
  final pending = <String>{};
  for (final w in words) {
    var hit = saved.contains(w.lower);
    if (!hit && resolver != null) {
      final lemmas = resolver.lemmasOf(w.lower);
      if (lemmas == null) {
        pending.add(w.lower);
      } else {
        hit = lemmas.any(saved.contains);
      }
    }
    if (!hit) continue;
    final rects = lineRects([
      for (var i = w.first; i <= w.last; i++)
        ui.Rect.fromLTRB(
          glyphs[i].box.left,
          glyphs[i].box.top,
          glyphs[i].box.right,
          glyphs[i].box.bottom,
        ),
    ]);
    if (rects.isEmpty) continue;
    out.add(
      VocabUnderline(
        chapter: w.chapter,
        start: w.start,
        end: w.end,
        rects: rects,
      ),
    );
  }
  return (underlines: out, pending: pending);
}
