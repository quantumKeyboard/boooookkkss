import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'wordnet_files.dart';

/// The `meta.schema` value; bump when the tables change (the app refuses a database it does not know).
const wordNetDbSchemaVersion = 1;

const _dataFiles = {'noun': 'n', 'verb': 'v', 'adj': 'a', 'adv': 'r'};

const _schema = '''
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE words(id INTEGER PRIMARY KEY, lemma TEXT NOT NULL UNIQUE);
CREATE TABLE synsets(id INTEGER PRIMARY KEY, pos TEXT NOT NULL, gloss TEXT NOT NULL, examples TEXT);
CREATE TABLE senses(word_id INTEGER NOT NULL, synset_id INTEGER NOT NULL, rank INTEGER NOT NULL, seq INTEGER NOT NULL,
  PRIMARY KEY(word_id, synset_id)) WITHOUT ROWID;
CREATE TABLE antonyms(word_id INTEGER NOT NULL, synset_id INTEGER NOT NULL,
  ant_word_id INTEGER NOT NULL, ant_synset_id INTEGER NOT NULL);
CREATE TABLE exceptions(form TEXT NOT NULL, pos TEXT NOT NULL, lemma TEXT NOT NULL,
  PRIMARY KEY(form, pos, lemma)) WITHOUT ROWID;
''';

const _indexes = '''
CREATE INDEX senses_by_synset ON senses(synset_id);
CREATE INDEX antonyms_by_sense ON antonyms(word_id, synset_id);
''';

/// Builds the lookup database from a WordNet 3.0 `dict/` directory into [output] (replaced if it exists). Throws a
/// [WordNetFormatException] naming the file and line of the first malformed line; then no output is left.
Future<void> buildWordNetDb({
  required Directory wordnetDict,
  required File output,
  required String licenseText,
  String? sourceSha256,
  DateTime? now,
}) async {
  final synsets = <RawSynset>[];
  for (final entry in _dataFiles.entries) {
    final name = 'data.${entry.key}';
    final lines = await _lines(wordnetDict, name);
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].isEmpty || lines[i].startsWith(' ')) {
        continue; // licence header
      }
      synsets.add(parseDataLine(lines[i], file: name, lineNo: i + 1));
    }
  }
  // rank of a (pos, lemma, synset offset): its position in the index file's list
  final ranks = <String, int>{};
  for (final entry in _dataFiles.entries) {
    final name = 'index.${entry.key}';
    final lines = await _lines(wordnetDict, name);
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].isEmpty || lines[i].startsWith(' ')) continue;
      final r = parseIndexLine(lines[i], file: name, lineNo: i + 1);
      for (var k = 0; k < r.offsets.length; k++) {
        ranks['${entry.value}|${r.lemma}|${r.offsets[k]}'] = k;
      }
    }
  }
  final exceptions = <({String form, String pos, String lemma})>[];
  for (final entry in _dataFiles.entries) {
    final name = '${entry.key}.exc';
    final lines = await _lines(wordnetDict, name);
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].trim().isEmpty) continue;
      final r = parseExceptionLine(lines[i], file: name, lineNo: i + 1);
      for (final lemma in r.lemmas) {
        exceptions.add((form: r.form, pos: entry.value, lemma: lemma));
      }
    }
  }

  final temp = File('${output.path}.building');
  if (temp.existsSync()) temp.deleteSync();
  output.parent.createSync(recursive: true);
  final db = sqlite3.open(temp.path);
  try {
    db.execute('PRAGMA journal_mode = OFF; PRAGMA synchronous = OFF;');
    db.execute(_schema);
    db.execute('BEGIN');
    final stamp = (now ?? DateTime.now()).toUtc().toIso8601String();
    final meta = db.prepare('INSERT INTO meta(key, value) VALUES (?, ?)');
    for (final kv in {
      'schema': '$wordNetDbSchemaVersion',
      'wordnet': '3.0',
      'built': stamp,
      'license': licenseText,
      'source_sha256': ?sourceSha256,
    }.entries) {
      meta.execute([kv.key, kv.value]);
    }
    meta.close();

    final wordIds = <String, int>{};
    final insertWord = db.prepare('INSERT INTO words(lemma) VALUES (?)');
    int wordId(String lemma) => wordIds.putIfAbsent(lemma, () {
      insertWord.execute([lemma]);
      return db.lastInsertRowId;
    });
    final synsetIds = <String, int>{};
    final byKey = <String, RawSynset>{};
    final insertSynset = db.prepare(
      'INSERT INTO synsets(pos, gloss, examples) VALUES (?, ?, ?)',
    );
    final insertSense = db.prepare(
      'INSERT OR IGNORE INTO senses(word_id, synset_id, rank, seq) VALUES (?, ?, ?, ?)',
    );
    for (final s in synsets) {
      insertSynset.execute([
        s.pos,
        s.definition,
        s.examples.isEmpty ? null : s.examples.join('\n'),
      ]);
      final id = db.lastInsertRowId;
      synsetIds[s.key] = id;
      byKey[s.key] = s;
      for (var i = 0; i < s.words.length; i++) {
        final w = s.words[i];
        insertSense.execute([
          wordId(w),
          id,
          ranks['${s.pos}|$w|${s.offset}'] ?? 9999,
          i,
        ]);
      }
    }
    final insertAntonym = db.prepare(
      'INSERT INTO antonyms(word_id, synset_id, ant_word_id, ant_synset_id) VALUES (?, ?, ?, ?)',
    );
    for (final s in synsets) {
      for (final a in s.antonyms) {
        final target = byKey[a.targetKey];
        if (target == null ||
            a.sourceWord > s.words.length ||
            a.targetWord > target.words.length) {
          throw WordNetFormatException(
            'data.${_fileOf(s.pos)}',
            0,
            'antonym pointer of synset ${s.key} to ${a.targetKey} word ${a.targetWord} does not resolve',
          );
        }
        insertAntonym.execute([
          wordIds[s.words[a.sourceWord - 1]],
          synsetIds[s.key],
          wordIds[target.words[a.targetWord - 1]],
          synsetIds[a.targetKey],
        ]);
      }
    }
    final insertException = db.prepare(
      'INSERT OR IGNORE INTO exceptions(form, pos, lemma) VALUES (?, ?, ?)',
    );
    for (final e in exceptions) {
      insertException.execute([e.form, e.pos, e.lemma]);
    }
    for (final st in [
      insertWord,
      insertSynset,
      insertSense,
      insertAntonym,
      insertException,
    ]) {
      st.close();
    }
    db.execute('COMMIT');
    db.execute(_indexes);
    db.execute('ANALYZE');
    db.execute('VACUUM');
    db.close();
    if (output.existsSync()) output.deleteSync();
    temp.renameSync(output.path);
  } on Object {
    db.close();
    if (temp.existsSync()) temp.deleteSync();
    rethrow;
  }
}

String _fileOf(String pos) =>
    _dataFiles.entries.firstWhere((e) => e.value == pos).key;

Future<List<String>> _lines(Directory dir, String name) async {
  final f = File('${dir.path}${Platform.pathSeparator}$name');
  if (!f.existsSync()) {
    throw WordNetFormatException(name, 0, 'file not found in ${dir.path}');
  }
  return f.readAsLines();
}
