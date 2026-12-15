import 'dart:io';

import 'package:dictionary/builder.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

const _sample = 'test/data/dict';
const _license = 'WordNet sample licence text\nsecond line';

void main() {
  late Directory tmp;
  late File out;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('wn_builder_');
    out = File('${tmp.path}/wn.db');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<Database> build({Directory? dict}) async {
    await buildWordNetDb(
      wordnetDict: dict ?? Directory(_sample),
      output: out,
      licenseText: _license,
      sourceSha256: 'abc123',
    );
    return sqlite3.open(out.path, mode: OpenMode.readOnly);
  }

  List<Map<String, Object?>> rows(
    Database db,
    String sql, [
    List<Object?> p = const [],
  ]) => db.select(sql, p).map((r) => Map<String, Object?>.of(r)).toList();

  test(
    'meta carries the schema, the version, the source and the licence',
    () async {
      final db = await build();
      final meta = {
        for (final r in db.select('SELECT key, value FROM meta'))
          r['key']: r['value'],
      };
      expect(meta['schema'], '1');
      expect(meta['wordnet'], '3.0');
      expect(meta['license'], _license);
      expect(meta['source_sha256'], 'abc123');
      expect(meta['built'], isNotEmpty);
      db.close();
    },
  );

  test(
    'words are lower-case with spaces for underscores, one row each',
    () async {
      final db = await build();
      final lemmas = db
          .select('SELECT lemma FROM words')
          .map((r) => r['lemma'] as String)
          .toSet();
      expect(
        lemmas,
        containsAll([
          'ice cream',
          'icecream',
          'computer mouse',
          'sunday',
          "lord's day",
          'run',
          'tally',
        ]),
      );
      expect(
        db
            .select("SELECT count(*) c FROM words WHERE lemma = 'run'")
            .first['c'],
        1,
      );
      expect(
        lemmas.any((l) => l != l.toLowerCase() || l.contains('_')),
        isFalse,
      );
      db.close();
    },
  );

  test(
    'synsets: pos letters, satellites become a, gloss split from examples',
    () async {
      final db = await build();
      final glad = rows(
        db,
        "SELECT s.pos FROM synsets s JOIN senses e ON e.synset_id = s.id JOIN words w ON w.id = e.word_id WHERE w.lemma = 'glad'",
      );
      expect(glad.single['pos'], 'a');
      final run = rows(
        db,
        "SELECT s.gloss, s.examples FROM synsets s JOIN senses e ON e.synset_id = s.id JOIN words w ON w.id = e.word_id WHERE w.lemma = 'run' AND s.pos = 'n' ORDER BY e.rank",
      );
      expect(
        run.first['gloss'],
        'the act of running; traveling on foot at a fast pace',
      );
      expect(
        run.first['examples'],
        'he broke into a run\nhis daily run keeps him fit',
      );
      final mouse = rows(
        db,
        "SELECT s.gloss, s.examples FROM synsets s JOIN senses e ON e.synset_id = s.id JOIN words w ON w.id = e.word_id WHERE w.lemma = 'computer mouse'",
      );
      expect(
        mouse.single['gloss'],
        startsWith('a hand-operated electronic device'),
      );
      expect(
        mouse.single['gloss'],
        contains('on the bottom of the device is a ball'),
      );
      expect(
        mouse.single['examples'],
        'a mouse takes much more room than a trackball',
      );
      final sunday = rows(
        db,
        "SELECT s.examples FROM synsets s JOIN senses e ON e.synset_id = s.id JOIN words w ON w.id = e.word_id WHERE w.lemma = 'sunday'",
      );
      expect(sunday.single['examples'], isNull);
      db.close();
    },
  );

  test('senses are ranked in WordNet sense order', () async {
    final db = await build();
    List<Object?> glossesOf(String lemma, String pos) => db
        .select(
          'SELECT s.gloss FROM senses e JOIN words w ON w.id = e.word_id JOIN synsets s ON s.id = e.synset_id WHERE w.lemma = ? AND s.pos = ? ORDER BY e.rank',
          [lemma, pos],
        )
        .map((r) => (r['gloss'] as String).split(';').first)
        .toList();
    expect(glossesOf('party', 'n'), [
      'a group of people gathered together for pleasure',
      'an organization to gain political power',
    ]);
    expect(glossesOf('run', 'n').first, 'the act of running');
    expect(glossesOf('run', 'v'), hasLength(2));
    db.close();
  });

  test('a word with several parts of speech has a sense for each', () async {
    final db = await build();
    final pos = db
        .select(
          "SELECT DISTINCT s.pos FROM senses e JOIN words w ON w.id = e.word_id JOIN synsets s ON s.id = e.synset_id WHERE w.lemma = 'good' ORDER BY s.pos",
        )
        .map((r) => r['pos'])
        .toList();
    expect(pos, ['a', 'n']);
    db.close();
  });

  test('antonyms follow the lexical pointers, both ways', () async {
    final db = await build();
    final pairs = db
        .select(
          'SELECT a.lemma AS w, b.lemma AS ant FROM antonyms n JOIN words a ON a.id = n.word_id JOIN words b ON b.id = n.ant_word_id',
        )
        .map((r) => '${r['w']}>${r['ant']}')
        .toSet();
    expect(pairs, {
      'good>bad',
      'bad>good',
      'happy>unhappy',
      'unhappy>happy',
      'well>badly',
      'badly>well',
    });
    db.close();
  });

  test('exceptions are stored by form and part of speech', () async {
    final db = await build();
    final e = db
        .select('SELECT form, pos, lemma FROM exceptions')
        .map((r) => '${r['form']}/${r['pos']}/${r['lemma']}')
        .toSet();
    expect(
      e,
      containsAll([
        'mice/n/mouse',
        'geese/n/goose',
        'running/v/run',
        'ran/v/run',
        'better/a/good',
        'better/r/well',
        'was/v/be',
      ]),
    );
    db.close();
  });

  test('adjective position markers are not part of the word', () async {
    final dict = Directory('${tmp.path}/dict')..createSync();
    for (final f in Directory(_sample).listSync().whereType<File>()) {
      f.copySync('${dict.path}/${f.uri.pathSegments.last}');
    }
    File('${dict.path}/data.adj').writeAsStringSync(
      '00000900 00 a 01 fine(p) 0 000 | satisfactory; "a fine day"  \n',
      mode: FileMode.append,
    );
    final db = await build(dict: dict);
    expect(
      db.select("SELECT count(*) c FROM words WHERE lemma = 'fine'").first['c'],
      1,
    );
    expect(
      db
          .select("SELECT count(*) c FROM words WHERE lemma LIKE '%(%'")
          .first['c'],
      0,
    );
    db.close();
  });

  test('a malformed line fails with its file and line number', () async {
    final dict = Directory('${tmp.path}/bad')..createSync();
    for (final f in Directory(_sample).listSync().whereType<File>()) {
      f.copySync('${dict.path}/${f.uri.pathSegments.last}');
    }
    final noun = File('${dict.path}/data.noun');
    final lines = noun.readAsLinesSync();
    final broken = lines.length + 1;
    noun.writeAsStringSync('${lines.join('\n')}\nnot a synset line | gloss\n');
    await expectLater(
      buildWordNetDb(wordnetDict: dict, output: out, licenseText: _license),
      throwsA(
        isA<WordNetFormatException>().having(
          (e) => e.toString(),
          'message',
          allOf(contains('data.noun'), contains('$broken')),
        ),
      ),
    );
    expect(out.existsSync(), isFalse, reason: 'no half-built database is left');
  });

  test('building again replaces the output', () async {
    (await build()).close();
    final db = await build();
    expect(db.select('SELECT count(*) c FROM meta').first['c'], greaterThan(0));
    expect(
      db.select("SELECT count(*) c FROM words WHERE lemma = 'run'").first['c'],
      1,
    );
    db.close();
  });

  test('seq keeps the order of the words inside a synset', () async {
    final db = await build();
    final order = db
        .select(
          "SELECT w.lemma FROM senses e JOIN words w ON w.id = e.word_id WHERE e.synset_id = (SELECT e2.synset_id FROM senses e2 JOIN words w2 ON w2.id = e2.word_id WHERE w2.lemma = 'social affair') ORDER BY e.seq",
        )
        .map((r) => r['lemma'])
        .toList();
    expect(order, ['party', 'social gathering', 'social affair']);
    db.close();
  });
}
