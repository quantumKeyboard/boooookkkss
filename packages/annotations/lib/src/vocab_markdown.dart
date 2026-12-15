part of 'markdown.dart';

/// One saved card of a word, with what the note needs to say where it came from.
final class VocabExportCard {
  const VocabExportCard({required this.card, this.bookNoteName, this.location});

  final VocabCard card;

  /// The name of the book's note in `Books/` (with or without `.md`); null when the card has no book.
  final String? bookNoteName;

  /// Where in the book ("Chapter 3", "p. 12"), for people; null when unknown.
  final String? location;
}

/// The file name of the note of [lemma]: the lemma lower-cased and made safe like [exportFileName] (no `<>:"/\|?*#^[]`,
/// no control characters or trailing dots, not a Windows device name, at most 120 characters), plus `.md`.
String exportWordFileName(String lemma) => '${_safe(lemma.toLowerCase())}.md';

/// Characters Markdown (and Obsidian's tags and links) would read as markup inside a line of running text.
final _inlineMarkup = RegExp(r'[\\*_`\[\]<#]');

String _escapeInline(String s) =>
    s.replaceAllMapped(_inlineMarkup, (m) => '\\${m[0]}');

String _oneLine(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

String _noteName(String name) => name.toLowerCase().endsWith('.md')
    ? name.substring(0, name.length - 3)
    : name;

final _letter = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _isLetter(String s, int i) =>
    i >= 0 && i < s.length && _letter.hasMatch(s[i]);

/// Length of the common ending of [a] and [b].
int _commonSuffix(String a, String b) {
  var n = 0;
  while (n < a.length &&
      n < b.length &&
      a[a.length - 1 - n] == b[b.length - 1 - n]) {
    n++;
  }
  return n;
}

/// The sentence with the saved word in bold. The word is the whole-word occurrence (case-insensitive) whose preceding text
/// agrees best with the end of the range's stored `prefix`; with no prefix, or no agreement, the first one. A sentence
/// without the word is returned plain.
String _boldWord(VocabCard card, String sentence) {
  final word = card.word;
  if (word.isEmpty) return _escapeInline(sentence);
  final lower = sentence.toLowerCase();
  final w = word.toLowerCase();
  // Not trimmed: the space before the word is part of what tells the occurrences apart.
  final prefix = (card.range?.prefix ?? '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .toLowerCase();
  // Scripts written without spaces have no word boundaries to check.
  final spaced = !word.runes.any(_noSpaceScript);
  int? best;
  var bestScore = -1;
  var from = 0;
  while (true) {
    final at = lower.indexOf(w, from);
    if (at < 0) break;
    from = at + 1;
    if (spaced &&
        (_isLetter(sentence, at - 1) || _isLetter(sentence, at + w.length))) {
      continue;
    }
    final score = _commonSuffix(lower.substring(0, at), prefix);
    if (score > bestScore) {
      best = at;
      bestScore = score;
    }
  }
  if (best == null) return _escapeInline(sentence);
  final end = best + word.length;
  return '${_escapeInline(sentence.substring(0, best))}'
      '**${_escapeInline(sentence.substring(best, end))}**'
      '${_escapeInline(sentence.substring(end))}';
}

/// Markdown for one saved word (file `Vocabulary/<exportWordFileName>`): YAML frontmatter (word, saved, books as wiki
/// links, tags: vocabulary, exported), the definitions saved with the first card that has any, then one block per card:
/// the sentence as a `>` quote with the word in bold, then `— [[<book note name>]]` and the location. Nothing
/// depends on the time but the `exported:` stamp.
String renderVocabNote(
  String lemma,
  List<VocabExportCard> cards, {
  required DateTime now,
}) {
  final ordered = [...cards]
    ..sort((a, b) => a.card.createdAt.compareTo(b.card.createdAt));
  final links = <String>[];
  for (final c in ordered) {
    final name = c.bookNoteName;
    if (name == null) continue;
    final link = '[[${_noteName(name)}]]';
    if (!links.contains(link)) links.add(link);
  }
  VocabSnapshot? snapshot;
  for (final c in ordered) {
    if (c.card.snapshot != null && c.card.snapshot!.senses.isNotEmpty) {
      snapshot = c.card.snapshot;
      break;
    }
  }
  final out = StringBuffer()
    ..writeln('---')
    ..writeln('word: ${_yaml(lemma)}');
  if (ordered.isNotEmpty) {
    out.writeln('saved: ${_date(ordered.first.card.createdAt)}');
  }
  out
    ..writeln('books: [${links.map(_yaml).join(', ')}]')
    ..writeln('tags: [vocabulary]')
    ..writeln('exported: ${now.toUtc().toIso8601String()}')
    ..writeln('---')
    ..writeln()
    ..writeln('# ${_escapeInline(_oneLine(lemma))}');
  if (snapshot != null) {
    out
      ..writeln()
      ..writeln('## Definitions')
      ..writeln();
    for (final s in snapshot.senses) {
      final syn = s.synonyms.isEmpty
          ? ''
          : ' (synonyms: ${s.synonyms.map((x) => _escapeInline(_oneLine(x))).join(', ')})';
      out.writeln(
        '- *${_escapeInline(_oneLine(s.pos))}* — '
        '${_escapeInline(_oneLine(s.gloss))}$syn',
      );
    }
  }
  out
    ..writeln()
    ..writeln('## Seen in');
  if (ordered.isEmpty) {
    out
      ..writeln()
      ..writeln('_Not saved from any book._');
  }
  for (final c in ordered) {
    final sentence = _oneLine(displayQuote(c.card.sentence ?? ''));
    out.writeln();
    if (sentence.isNotEmpty) {
      out.writeln('> ${_boldWord(c.card, sentence)}');
    }
    final name = c.bookNoteName;
    final where = _oneLine(c.location ?? '');
    final parts = [
      if (name != null) '[[${_noteName(name)}]]',
      if (where.isNotEmpty) _escapeInline(where),
    ];
    if (parts.isNotEmpty) {
      if (sentence.isNotEmpty) out.writeln();
      out.writeln('— ${parts.join(' · ')}');
    } else if (sentence.isEmpty) {
      out.writeln('_${_escapeInline(c.card.word)}_');
    }
  }
  return out.toString();
}
