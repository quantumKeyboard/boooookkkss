import 'dart:convert';

import 'text_range.dart';

/// One sense kept on a vocabulary card.
final class VocabSense {
  const VocabSense({
    required this.pos,
    required this.gloss,
    required this.synonyms,
  });

  /// Part of speech by name (`noun`, `verb`, `adjective`, `adverb`).
  final String pos;
  final String gloss;
  final List<String> synonyms;

  Map<String, Object?> toJson() => {
    'pos': pos,
    'gloss': gloss,
    'synonyms': synonyms,
  };

  factory VocabSense.fromJson(Map<String, Object?> json) => VocabSense(
    pos: json['pos']! as String,
    gloss: json['gloss']! as String,
    synonyms: [
      for (final s in (json['synonyms'] as List?) ?? const []) s as String,
    ],
  );

  @override
  bool operator ==(Object other) =>
      other is VocabSense &&
      other.pos == pos &&
      other.gloss == gloss &&
      _same(other.synonyms, synonyms);

  @override
  int get hashCode => Object.hash(pos, gloss, Object.hashAll(synonyms));
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// What a vault card shows of the dictionary entry as it was when the word was saved, so the card works offline and
/// without the database (docs/modules/dictionary.md, "domain additions").
final class VocabSnapshot {
  const VocabSnapshot({required this.senses});

  /// Up to three senses, WordNet's order.
  final List<VocabSense> senses;

  Map<String, Object?> toJson() => {
    'senses': [for (final s in senses) s.toJson()],
  };

  String toJsonString() => jsonEncode(toJson());

  factory VocabSnapshot.fromJsonString(String source) =>
      VocabSnapshot.fromJson(jsonDecode(source) as Map<String, Object?>);

  factory VocabSnapshot.fromJson(Map<String, Object?> json) => VocabSnapshot(
    senses: [
      for (final s in json['senses']! as List)
        VocabSense.fromJson((s as Map).cast<String, Object?>()),
    ],
  );

  /// Reads a stored snapshot; null when it is missing or not understood (never throws).
  static VocabSnapshot? tryParse(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      return VocabSnapshot.fromJsonString(source);
    } on Object {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is VocabSnapshot &&
      other.senses.length == senses.length &&
      [for (var i = 0; i < senses.length; i++) senses[i] == other.senses[i]]
          .every((e) => e);

  @override
  int get hashCode => Object.hashAll(senses);
}

/// A saved word.
final class VocabCard {
  const VocabCard({
    required this.id,
    required this.word,
    required this.lemma,
    required this.createdAt,
    this.bookId,
    this.range,
    this.sentence,
    this.snapshot,
  });

  final String id;

  /// As it appeared in the book ("Running").
  final String word;

  /// Lower-case lemma ("run"); the word lower-cased when WordNet has none.
  final String lemma;

  /// The book it was saved from; null for a lookup made without a book.
  final String? bookId;

  /// The word's anchored range in its chapter (quote = the word, prefix and suffix as annotations).
  final TextRange? range;

  /// The sentence it was found in.
  final String? sentence;

  /// The definition at save time; null when the word was not in WordNet.
  final VocabSnapshot? snapshot;
  final DateTime createdAt;

  VocabCard copyWith({String? sentence, VocabSnapshot? snapshot}) => VocabCard(
    id: id,
    word: word,
    lemma: lemma,
    createdAt: createdAt,
    bookId: bookId,
    range: range,
    sentence: sentence ?? this.sentence,
    snapshot: snapshot ?? this.snapshot,
  );

  @override
  bool operator ==(Object other) =>
      other is VocabCard &&
      other.id == id &&
      other.word == word &&
      other.lemma == lemma &&
      other.bookId == bookId &&
      other.range == range &&
      other.sentence == sentence &&
      other.snapshot == snapshot &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(
    id,
    word,
    lemma,
    bookId,
    range,
    sentence,
    snapshot,
    createdAt,
  );

  @override
  String toString() => 'VocabCard($id, $word → $lemma)';
}
