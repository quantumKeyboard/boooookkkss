import 'package:data/data.dart';
import 'package:dictionary/dictionary.dart';
import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../annotations/annotation_actions.dart' show captureRange;
import 'lookup_controller.dart';

/// Chapter text read on each side of the word to find its sentence (docs/modules/dictionary.md).
const sentenceWindow = 600;

/// Senses kept on a card, and synonyms kept per sense.
const snapshotSenses = 3;
const snapshotSynonyms = 8;

final _notWord = RegExp(r'[^\p{L}\p{N}]', unicode: true);

/// A word as it stands in the book, without the punctuation that sat against it ("'hello'" → hello).
typedef BookWord = ({String word, Anchor start, Anchor end});

/// [word] at [start, end) with leading and trailing characters that are not letters or digits cut off, moving the
/// anchors with them; null when nothing is left.
BookWord? trimBookWord(String word, Anchor start, Anchor end) {
  var a = 0, b = word.length;
  while (a < b && _notWord.hasMatch(word[a])) {
    a++;
  }
  while (b > a && _notWord.hasMatch(word[b - 1])) {
    b--;
  }
  if (a == b) return null;
  return (
    word: word.substring(a, b),
    start: Anchor(
      bookId: start.bookId,
      chapter: start.chapter,
      offset: start.offset + a,
    ),
    end: Anchor(
      bookId: end.bookId,
      chapter: end.chapter,
      offset: end.offset - (word.length - b),
    ),
  );
}

/// The lemma a card for [state] is filed under: WordNet's when the word is in it, else the word lower-cased.
String? lemmaFor(LookupState state, String word) => switch (state) {
  LookupFound(:final entry) => entry.word.toLowerCase(),
  LookupNoEntry() => word.toLowerCase(),
  _ => null,
};

/// The snapshot a card keeps of [entry]: the first [snapshotSenses] senses, at most [snapshotSynonyms] synonyms each.
VocabSnapshot snapshotOf(Entry entry) => VocabSnapshot(
  senses: [
    for (final s in entry.senses.take(snapshotSenses))
      VocabSense(
        pos: s.pos.name,
        gloss: s.gloss,
        synonyms: s.synonyms.take(snapshotSynonyms).toList(),
      ),
  ],
);

/// Saves and removes vault cards for words of one open book.
final class VocabSaver {
  const VocabSaver({required this.repo, required this.doc});

  final VocabRepo repo;
  final BookDocument doc;

  /// Saves the word at [start, end) (as [word] reads in the book): its anchored range with context, the sentence
  /// around it, and [entry]'s snapshot when WordNet has it. Saving the same lemma at the same place again returns the
  /// card that is there.
  Future<VocabCard> save({
    required String word,
    required Anchor start,
    required Anchor end,
    Entry? entry,
  }) async {
    final w = trimBookWord(word, start, end);
    final surface = w?.word ?? word;
    final from = w?.start ?? start;
    final to = w?.end ?? end;
    final range = await captureRange(doc, from, to);
    final len = await doc.chapterLength(from.chapter);
    final lo = (from.offset - sentenceWindow).clamp(0, len);
    final hi = (to.offset + sentenceWindow).clamp(lo, len);
    final window = await doc.chapterTextRange(from.chapter, lo, hi);
    final sentence = sentenceAround(window, from.offset - lo, to.offset - lo);
    return repo.add(
      word: surface,
      lemma: (entry?.word ?? surface).toLowerCase(),
      bookId: from.bookId,
      range: range,
      sentence: sentence.isEmpty ? null : sentence,
      snapshot: entry == null ? null : snapshotOf(entry),
    );
  }

  Future<void> remove(VocabCard card) => repo.delete(card.id);
}
