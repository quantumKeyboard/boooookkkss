# Proposal (T602): `Sense` needs to say which lemma it belongs to

**Status:** APPLIED (owner approved 2026-12-15; was: OK needed: it adds a field to the FINAL `docs/modules/dictionary.md` "Public API").

## Problem
`lookup("running")` must return the verb senses of **run** (acceptance of F-VOC-01) and also the noun/adjective senses of
**running**, which is itself a WordNet lemma. Likewise `lookup("saw")` has the noun *saw* and the verb *see*.
`Entry` has one `word` (the lemma) and `Sense` has no lemma, so the popup could not tell which lemma a sense belongs to,
and `Sense.synonyms` ("other words of the synset") would be ambiguous.

## Proposed change (additive)
```dart
final class Sense {
  String lemma;            // NEW: the lemma this sense is of ("run" for the verb senses of "running")
  PartOfSpeech pos; String gloss; List<String> examples; List<String> synonyms; List<String> antonyms;
}
// Entry.word stays: the first sense's lemma ("run" if the queried form is only an inflection; the queried form when it is a lemma).
```
Senses are ordered by lemma group (the queried form first when it is a lemma), then part of speech, then rank.
`VocabSnapshot` / `VocabSense` (domain) are unchanged: a card stores the lemma of the entry it was saved from.

## Alternatives
- Keep `Sense` as is and make `Entry` hold only one lemma: then "running" shows only the noun, and F-VOC-01's
  "running → run" would not hold.
- One `Entry` per lemma (`Future<List<Entry>> lookup`): changes the `lookup` signature instead.
