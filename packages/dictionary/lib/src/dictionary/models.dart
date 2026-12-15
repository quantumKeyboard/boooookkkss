import 'dart:io';

import 'wordnet_dictionary.dart';

/// WordNet's four parts of speech (stored as `n v a r`).
enum PartOfSpeech {
  noun('n'),
  verb('v'),
  adjective('a'),
  adverb('r');

  const PartOfSpeech(this.letter);

  final String letter;

  static PartOfSpeech fromLetter(String letter) =>
      values.firstWhere((p) => p.letter == letter);
}

/// One WordNet sense of a lemma.
final class Sense {
  const Sense({
    required this.lemma,
    required this.pos,
    required this.gloss,
    required this.examples,
    required this.synonyms,
    required this.antonyms,
  });

  /// The lemma this is a sense of ("run" for the verb senses of "running").
  final String lemma;
  final PartOfSpeech pos;
  final String gloss;
  final List<String> examples;

  /// The other words of the synset, in WordNet order.
  final List<String> synonyms;

  /// Lexical antonyms of this lemma in this synset.
  final List<String> antonyms;

  @override
  String toString() => 'Sense($lemma ${pos.name}: $gloss)';
}

/// What WordNet knows about a word.
final class Entry {
  const Entry({
    required this.word,
    required this.queried,
    required this.senses,
  });

  /// The first sense's lemma: the queried form when it is a lemma, else its lemma ("run" for "ran").
  final String word;

  /// What was asked, normalised ("running").
  final String queried;

  /// By lemma (the queried form first), then part of speech, then WordNet's sense order.
  final List<Sense> senses;

  @override
  String toString() =>
      'Entry($word, queried: $queried, ${senses.length} senses)';
}

/// No usable WordNet database is installed (missing, unreadable or of another schema).
final class DictionaryUnavailable implements Exception {
  const DictionaryUnavailable([this.message = 'No dictionary is installed']);

  final String message;

  @override
  String toString() => 'DictionaryUnavailable: $message';
}

/// Offline dictionary and thesaurus. Every query runs in a worker isolate, never on the caller's.
abstract interface class Dictionary {
  /// Opens the database at [file] in a long-lived worker isolate. Throws [DictionaryUnavailable] when the file is
  /// missing or is not a WordNet database this version understands.
  static Future<Dictionary> open(File file) => WordNetDictionary.open(file);

  /// null when the word (or any of its lemmas) is not in WordNet. Normalises first (trim, lower-case, curly → straight
  /// apostrophe, edge punctuation stripped, `_` and white space → one space), then lemmatises per part of speech with
  /// WordNet's morphy: the exception list, then the detachment rules; the word itself counts when it is a lemma.
  Future<Entry?> lookup(String word);

  /// Lower-case lemma(s) of each of [words] in one round trip (for underlines): word → lemmas ({} when unknown).
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words);

  /// Ends the worker isolate. Later calls throw [StateError]. Safe to call twice.
  Future<void> close();
}
