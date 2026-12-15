---
id: 602
title: "Dictionary lookup with morphy lemmatisation in a worker isolate"
phase: 6
type: feature
status: in-progress
labels: [dictionary]
milestone: M6
blocked_by: [601]
features: [F-VOC-01]
modules: [dictionary]
---

# 602 · Dictionary lookup with morphy lemmatisation in a worker isolate

## Goal
`Dictionary.lookup` and `Dictionary.lemmas` answer from the built database, off the caller's isolate, with lemmatisation (running -> run).

## Read first
- docs/modules/dictionary.md 'Public API'
- packages/dictionary/lib/builder.dart (the schema)

## Tasks
- [ ] `Entry`, `Sense`, `PartOfSpeech`, `Dictionary`, `DictionaryUnavailable` as in the spec; `Dictionary.open(File)` starts a long-lived worker isolate with a read-only connection and a request/response port; `close()` ends it.
- [ ] Normalisation (trim, lower-case, curly -> straight apostrophe, strip edge punctuation, `_`/white space -> one space); morphy per part of speech: exception list, then WordNet's detachment rules (noun: s, ses, xes, zes, ches, shes, men, ies; verb: s, ies, es, es->e, ed, ed->e, ing, ing->e; adjective: er, est, er->e, est->e), keeping candidates present in `words`+`senses` for that part of speech; the word itself when it is a lemma; senses in part-of-speech then rank order.
- [ ] `lemmas(words)`: one round trip for many words, deduplicated, `{}` for unknown words.
- [ ] Table test of lemmatisation on the sample (running, ran, mice, better, parties, boxes, studies, was; an unknown word -> null; a multi-word lemma), concurrency (50 parallel lookups), `close()` then lookup throws, and a check that the caller isolate does no SQLite work.

## Acceptance
- F-VOC-01 step 1 holds on the sample: running -> run with definitions and synonyms.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Installing or downloading the database (603).
