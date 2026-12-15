---
id: 601
title: "WordNet builder: sample data, licence and the database schema"
phase: 6
type: feature
status: in-progress
labels: [dictionary, tooling]
milestone: M6
blocked_by: []
features: [F-VOC-01]
modules: [dictionary]
---

# 601 · WordNet builder: sample data, licence and the database schema

## Goal
`buildWordNetDb` turns WordNet-format files into the SQLite database of the spec, and `tool/build_wordnet_db.dart` runs it on the real WordNet 3.0. The database is built by script, never committed.

## Read first
- docs/modules/dictionary.md 'The WordNet database'
- WordNet's `wndb(5WN)` format notes in the tarball's `doc/` (data.* line layout, pointer symbols, `*.exc`)
- packages/dictionary/pubspec.yaml

## Tasks
- [ ] Add `sqlite3` to `packages/dictionary` (the same package the data module already gets through drift; `dependency-vetting`, noted in PROGRESS). Export `package:dictionary/builder.dart`.
- [ ] Parsers for `data.noun|verb|adj|adv` (synset id, pos, words with lex ids, `!` antonym pointers by word, gloss split into definition + quoted examples) and `noun|verb|adj|adv.exc`; satellites (`s`) become `a`; `_` becomes a space; lemmas lower-cased.
- [ ] `buildWordNetDb({wordnetDict, output, licenseText})` writes the schema (meta incl. the licence text, words, synsets, senses with rank from the index files' order, antonyms, exceptions), the indexes, `VACUUM`, and fails on any malformed line with its file and line number.
- [ ] A small committed sample in `packages/dictionary/test/data/dict/` in the real format (about 40 synsets: run/running/ran, mouse, good/better/bad, party, box, study, be, happy/unhappy, a word with two parts of speech, a multi-word lemma, a gloss with two examples) with tests asserting rows, antonyms and the licence in `meta`.
- [ ] Commit WordNet's `LICENSE` as `packages/dictionary/assets/WORDNET-LICENSE`. Git-ignore `build/wordnet/` and `app/windows/wordnet/*.db`.
- [ ] `tool/build_wordnet_db.dart [--src <dict dir> | --download] [--out <file>]`: `--download` fetches `https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz` into a new temp directory, verifies sha256 `640db279c949a88f61f851dd54ebbb22d003f8b90b85267042ef85a3781d3a52` and extracts it with `tar`; the default output is `build/wordnet/wordnet-3.0.db`. It also writes the `.gz` and prints size and sha256 of both. Run it once on the real data and record time and sizes in PROGRESS.

## Acceptance
- Sample-data tests pass; the real build completes; the licence text is inside the database and as a file.

## Verify
```bash
bash scripts/verify.sh --changed
dart run tool/build_wordnet_db.dart --download --out build/wordnet/wordnet-3.0.db
```

## Out of scope
- Lookup and lemmatisation (602). Hypernyms and other relations (not stored in V1). Committing any database.
