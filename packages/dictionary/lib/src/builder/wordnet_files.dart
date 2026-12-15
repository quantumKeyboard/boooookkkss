/// Parsers for the Princeton WordNet 3.0 `dict/` files (data.*, index.*, *.exc). Pure; one line in, one record out.
library;

/// A line of a WordNet file that does not have the documented layout.
final class WordNetFormatException implements Exception {
  WordNetFormatException(this.file, this.line, this.message);

  final String file;

  /// 1-based line number in [file].
  final int line;
  final String message;

  @override
  String toString() => 'WordNetFormatException: $file:$line: $message';
}

/// A lexical antonym pointer: word [sourceWord] of this synset is the opposite of word [targetWord] (both 1-based)
/// of synset [targetKey] (`<pos letter><offset>`).
final class RawAntonym {
  const RawAntonym(this.sourceWord, this.targetKey, this.targetWord);

  final int sourceWord;
  final String targetKey;
  final int targetWord;
}

/// One line of `data.noun|verb|adj|adv`.
final class RawSynset {
  const RawSynset({
    required this.pos,
    required this.offset,
    required this.words,
    required this.antonyms,
    required this.definition,
    required this.examples,
  });

  /// `n`, `v`, `a` or `r` (satellite adjectives are `a`).
  final String pos;
  final int offset;

  /// Lower-case lemmas (spaces for underscores), in WordNet order.
  final List<String> words;
  final List<RawAntonym> antonyms;
  final String definition;
  final List<String> examples;

  /// Identifies the synset across files: pointers refer to `<pos><offset>`.
  String get key => '$pos$offset';
}

/// Lower-case, `_` → space, trimmed.
String normaliseLemma(String raw) =>
    raw.replaceAll('_', ' ').trim().toLowerCase();

String _pos(String c) => c == 's' ? 'a' : c;

final _marker = RegExp(r'\((?:a|p|ip)\)$');
final _quoted = RegExp(r'"([^"]*)"');

/// Parses a synset line. Header lines (they start with a space) must be skipped by the caller.
RawSynset parseDataLine(
  String line, {
  required String file,
  required int lineNo,
}) {
  Never fail(String why) => throw WordNetFormatException(file, lineNo, why);
  final bar = line.indexOf(' | ');
  if (bar < 0) fail('no " | " before the gloss');
  final t = line
      .substring(0, bar)
      .split(' ')
      .where((s) => s.isNotEmpty)
      .toList();
  try {
    if (t.length < 5) fail('too few fields');
    final offset = int.parse(t[0]);
    final ss = t[2];
    if (ss.length != 1 || !'nvasr'.contains(ss)) {
      fail('unknown synset type "$ss"');
    }
    final wordCount = int.parse(t[3], radix: 16);
    var i = 4;
    final words = <String>[];
    for (var w = 0; w < wordCount; w++) {
      words.add(normaliseLemma(t[i].replaceFirst(_marker, '')));
      i += 2; // word, lex_id
    }
    final pointerCount = int.parse(t[i++]);
    final antonyms = <RawAntonym>[];
    for (var p = 0; p < pointerCount; p++) {
      final symbol = t[i];
      final target = int.parse(t[i + 1]);
      final targetPos = t[i + 2];
      final st = t[i + 3];
      i += 4;
      if (symbol != '!' || st.length != 4) continue;
      final source = int.parse(st.substring(0, 2), radix: 16);
      final targetWord = int.parse(st.substring(2), radix: 16);
      if (source == 0) continue; // semantic pointer
      antonyms.add(RawAntonym(source, '${_pos(targetPos)}$target', targetWord));
    }
    final gloss = line.substring(bar + 3).trim();
    final examples = <String>[];
    var definition = gloss;
    final cut = gloss.indexOf('; "');
    if (cut >= 0) {
      definition = gloss.substring(0, cut).trim();
      for (final m in _quoted.allMatches(gloss.substring(cut))) {
        final e = m.group(1)!.trim();
        if (e.isNotEmpty) examples.add(e);
      }
    }
    if (words.any((w) => w.isEmpty)) fail('empty word');
    return RawSynset(
      pos: _pos(ss),
      offset: offset,
      words: words,
      antonyms: antonyms,
      definition: definition,
      examples: examples,
    );
  } on WordNetFormatException {
    rethrow;
  } on Object catch (e) {
    fail('malformed synset line ($e)');
  }
}

/// Parses an `index.*` line into its lemma and its synset offsets in sense order (most frequent first).
({String lemma, List<int> offsets}) parseIndexLine(
  String line, {
  required String file,
  required int lineNo,
}) {
  final t = line.split(' ').where((s) => s.isNotEmpty).toList();
  try {
    final count = int.parse(t[2]);
    if (count < 1 || t.length < 3 + count) {
      throw const FormatException('synset count');
    }
    return (
      lemma: normaliseLemma(t[0]),
      offsets: [for (final o in t.sublist(t.length - count)) int.parse(o)],
    );
  } on Object catch (e) {
    throw WordNetFormatException(file, lineNo, 'malformed index line ($e)');
  }
}

/// Parses a `*.exc` line: an inflected form and its lemma(s).
({String form, List<String> lemmas}) parseExceptionLine(
  String line, {
  required String file,
  required int lineNo,
}) {
  final t = line.split(' ').where((s) => s.isNotEmpty).toList();
  if (t.length < 2) {
    throw WordNetFormatException(file, lineNo, 'expected "<form> <lemma>..."');
  }
  return (
    form: normaliseLemma(t[0]),
    lemmas: [for (final l in t.sublist(1)) normaliseLemma(l)],
  );
}
