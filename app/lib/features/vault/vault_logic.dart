import 'package:domain/domain.dart';

/// The text of [card] that a search looks through, lower-cased: word, lemma, every saved gloss and synonym, the
/// sentence and the book's title.
String searchTextOf(VocabCard card, String? bookTitle) {
  final b = StringBuffer()
    ..write(card.word)
    ..write('\n')
    ..write(card.lemma);
  for (final s in card.snapshot?.senses ?? const <VocabSense>[]) {
    b
      ..write('\n')
      ..write(s.gloss);
    for (final syn in s.synonyms) {
      b
        ..write('\n')
        ..write(syn);
    }
  }
  if (card.sentence != null) {
    b
      ..write('\n')
      ..write(card.sentence);
  }
  if (bookTitle != null) {
    b
      ..write('\n')
      ..write(bookTitle);
  }
  return b.toString().toLowerCase();
}

/// The cards that match [query] (every word of it, anywhere in [searchTextOf]) and, when [bookId] is set, come from that
/// book; order kept. [titles] maps book ids to titles.
List<VocabCard> filterCards(
  List<VocabCard> cards, {
  String query = '',
  String? bookId,
  Map<String, String> titles = const {},
}) {
  final terms = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();
  return [
    for (final c in cards)
      if ((bookId == null || c.bookId == bookId) &&
          (terms.isEmpty || _all(terms, searchTextOf(c, titles[c.bookId]))))
        c,
  ];
}

bool _all(List<String> terms, String text) {
  for (final t in terms) {
    if (!text.contains(t)) return false;
  }
  return true;
}

/// A piece of a sentence, and whether it is the saved word.
typedef SentencePart = ({String text, bool bold});

/// [sentence] split around the saved [word]: the first whole-word occurrence (case-insensitive) is bold. A sentence
/// without the word is one plain part.
List<SentencePart> sentenceParts(String sentence, String word) {
  if (word.isEmpty) return [(text: sentence, bold: false)];
  final lower = sentence.toLowerCase();
  final w = word.toLowerCase();
  // Han, Hiragana and Katakana have no word boundaries to check.
  final spaced = !_unspaced.hasMatch(word);
  var from = 0;
  while (true) {
    final at = lower.indexOf(w, from);
    if (at < 0) return [(text: sentence, bold: false)];
    final end = at + w.length;
    if (!spaced ||
        (!_letterAt(sentence, at - 1) && !_letterAt(sentence, end))) {
      return [
        if (at > 0) (text: sentence.substring(0, at), bold: false),
        (text: sentence.substring(at, end), bold: true),
        if (end < sentence.length) (text: sentence.substring(end), bold: false),
      ];
    }
    from = at + 1;
  }
}

final _unspaced = RegExp(
  r'[\u3040-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF]',
);

final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _letterAt(String s, int i) =>
    i >= 0 && i < s.length && _letter.hasMatch(s[i]);
