import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import 'morphy.dart';

const _order = ['n', 'v', 'a', 'r'];

/// Queries over an open WordNet database. Lives in the worker isolate; not thread-safe.
final class WordNetQuery {
  WordNetQuery(this._db)
    : _posOf = _db.prepare(
        'SELECT DISTINCT s.pos FROM words w JOIN senses e ON e.word_id = w.id '
        'JOIN synsets s ON s.id = e.synset_id WHERE w.lemma = ?',
      ),
      _exceptions = _db.prepare(
        'SELECT lemma FROM exceptions WHERE form = ? AND pos = ?',
      ),
      _senses = _db.prepare(
        'SELECT e.word_id, e.synset_id, s.gloss, s.examples FROM senses e '
        'JOIN words w ON w.id = e.word_id JOIN synsets s ON s.id = e.synset_id '
        'WHERE w.lemma = ? AND s.pos = ? ORDER BY e.rank, s.id',
      ),
      _synonyms = _db.prepare(
        'SELECT w.lemma FROM senses e JOIN words w ON w.id = e.word_id '
        'WHERE e.synset_id = ? AND e.word_id <> ? ORDER BY e.seq',
      ),
      _antonyms = _db.prepare(
        'SELECT w.lemma FROM antonyms a JOIN words w ON w.id = a.ant_word_id '
        'WHERE a.word_id = ? AND a.synset_id = ? ORDER BY a.rowid',
      );

  final Database _db;
  final PreparedStatement _posOf;
  final PreparedStatement _exceptions;
  final PreparedStatement _senses;
  final PreparedStatement _synonyms;
  final PreparedStatement _antonyms;

  final _posCache = <String, Set<String>>{};
  final _exceptionCache = <String, List<String>>{};

  /// Throws when [db] is not a WordNet database of the schema this code reads.
  static WordNetQuery open(Database db) {
    final rows = db.select("SELECT value FROM meta WHERE key = 'schema'");
    if (rows.isEmpty || rows.first['value'] != '1') {
      throw const DictionaryUnavailable('unknown database schema');
    }
    return WordNetQuery(db);
  }

  Set<String> _partsOf(String lemma) => _posCache.putIfAbsent(lemma, () {
    if (_posCache.length > 50000) _posCache.clear();
    return {
      for (final r in _posOf.select([lemma])) r['pos'] as String,
    };
  });

  List<String> _exceptionsOf(String form, String pos) =>
      _exceptionCache.putIfAbsent('$pos|$form', () {
        if (_exceptionCache.length > 50000) _exceptionCache.clear();
        return [
          for (final r in _exceptions.select([form, pos])) r['lemma'] as String,
        ];
      });

  /// Lemmas of [q] (already normalised) for every part of speech: pos letter → lemmas, best first.
  Map<String, List<String>> _lemmasByPos(String q) => {
    for (final pos in _order)
      pos: morphy(
        q,
        pos,
        inIndex: (w) => _partsOf(w).contains(pos),
        exceptions: (f) => _exceptionsOf(f, pos),
      ),
  };

  Entry? lookup(String word) {
    final q = normaliseQuery(word);
    if (q.isEmpty) return null;
    final byPos = _lemmasByPos(q);
    final lemmas = <String>{
      if (byPos.values.any((l) => l.contains(q))) q,
      for (final pos in _order) ...byPos[pos]!,
    }.toList();
    if (lemmas.isEmpty) return null;
    final senses = <Sense>[];
    for (final lemma in lemmas) {
      for (final pos in _order) {
        if (!byPos[pos]!.contains(lemma)) continue;
        for (final r in _senses.select([lemma, pos])) {
          final wordId = r['word_id'] as int;
          final synsetId = r['synset_id'] as int;
          final examples = r['examples'] as String?;
          senses.add(
            Sense(
              lemma: lemma,
              pos: PartOfSpeech.fromLetter(pos),
              gloss: r['gloss'] as String,
              examples: examples == null ? const [] : examples.split('\n'),
              synonyms: [
                for (final s in _synonyms.select([synsetId, wordId]))
                  s['lemma'] as String,
              ],
              antonyms: [
                for (final s in _antonyms.select([wordId, synsetId]))
                  s['lemma'] as String,
              ],
            ),
          );
        }
      }
    }
    if (senses.isEmpty) return null;
    return Entry(word: senses.first.lemma, queried: q, senses: senses);
  }

  Map<String, Set<String>> lemmas(List<String> words) {
    final out = <String, Set<String>>{};
    for (final w in words) {
      final q = normaliseQuery(w);
      out[w] = q.isEmpty
          ? <String>{}
          : {for (final l in _lemmasByPos(q).values) ...l};
    }
    return out;
  }

  void close() {
    for (final s in [_posOf, _exceptions, _senses, _synonyms, _antonyms]) {
      s.close();
    }
    _db.close();
  }
}
