// Spot checks and measurements on the real WordNet 3.0 database (T622). They run only when the database exists:
// `BK_WORDNET_DB=<path to wordnet-3.0.db>`, else `build/wordnet/wordnet-3.0.db` at the repo root (made by
// `dart run packages/dictionary/bin/build_wordnet.dart`). Without it the group is skipped, so a fresh clone stays green.
import 'dart:io';
import 'dart:math';

import 'package:dictionary/dictionary.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:test/test.dart';

File? _realDb() {
  final env = Platform.environment['BK_WORDNET_DB'];
  final candidates = [
    if (env != null && env.isNotEmpty) env,
    '../../build/wordnet/wordnet-3.0.db',
    'build/wordnet/wordnet-3.0.db',
  ];
  for (final c in candidates) {
    final f = File(c);
    if (f.existsSync()) return f;
  }
  return null;
}

double _ms(Duration d) => d.inMicroseconds / 1000;

double _percentile(List<Duration> sorted, double p) =>
    _ms(sorted[((sorted.length - 1) * p).round()]);

void main() {
  final file = _realDb();
  group(
    'real WordNet 3.0',
    skip: file == null
        ? 'no real database (set BK_WORDNET_DB or build into build/wordnet/)'
        : false,
    () {
      late Dictionary dict;
      late List<String> lemmaList;
      late int words;
      late int synsets;

      setUpAll(() async {
        final db = sql.sqlite3.open(file!.path, mode: sql.OpenMode.readOnly);
        words = db.select('SELECT count(*) c FROM words').first['c'] as int;
        synsets = db.select('SELECT count(*) c FROM synsets').first['c'] as int;
        lemmaList = [
          for (final r in db.select('SELECT lemma FROM words'))
            r['lemma'] as String,
        ];
        db.close();
        dict = await Dictionary.open(file);
      });
      tearDownAll(() async => dict.close());

      test('counts match WordNet 3.0 (147,306 words, 117,659 synsets)', () {
        print('REAL words=$words synsets=$synsets');
        expect(words, inInclusiveRange(147306 * 0.99, 147306 * 1.01));
        expect(synsets, inInclusiveRange(117659 * 0.99, 117659 * 1.01));
      });

      test('sizes: the database is under the 45 MB budget', () {
        final db = file!.lengthSync();
        final gz = File('${file.path}.gz');
        final gzSize = gz.existsSync() ? gz.lengthSync() : null;
        print(
          'REAL db=${(db / 1048576).toStringAsFixed(1)} MB ($db bytes), '
          'gz=${gzSize == null ? 'n/a' : '${(gzSize / 1048576).toStringAsFixed(1)} MB ($gzSize bytes)'}',
        );
        expect(db, lessThan(45 * 1048576));
      });

      // surface form (as it is written) → a lemma the entry must contain
      const known = <String, String>{
        'running': 'run',
        'ran': 'run',
        'runs': 'run',
        'mice': 'mouse',
        'better': 'good',
        'best': 'good',
        'geese': 'goose',
        'studies': 'study',
        'studied': 'study',
        'ice cream': 'ice cream',
        'Ice_Cream': 'ice cream',
        'children': 'child',
        'wolves': 'wolf',
        'went': 'go',
        'was': 'be',
        'dogs': 'dog',
        'boxes': 'box',
        'parties': 'party',
        'happier': 'happy',
        'feet': 'foot',
        'men': 'man',
        'women': 'woman',
        'teeth': 'tooth',
        'knives': 'knife',
        'wives': 'wife',
        'looking': 'look',
        'cats': 'cat',
        'bigger': 'big',
        'carried': 'carry',
        'flies': 'fly',
        'analyses': 'analysis',
        'phenomena': 'phenomenon',
        'criteria': 'criterion',
        'oxen': 'ox',
        'happy': 'happy',
        'serendipity': 'serendipity',
        'ephemeral': 'ephemeral',
        'dictionary': 'dictionary',
        'flowers': 'flower',
        'told': 'tell',
      };

      test('${known.length} known words resolve to their lemma', () async {
        final wrong = <String>[];
        for (final e in known.entries) {
          final entry = await dict.lookup(e.key);
          final lemmas = {for (final s in entry?.senses ?? <Sense>[]) s.lemma};
          if (!lemmas.contains(e.value)) {
            wrong.add('${e.key}: wanted ${e.value}, got $lemmas');
          }
        }
        expect(wrong, isEmpty);
      });

      test('words that are not English are not found', () async {
        for (final w in ['xyzzyq', 'qwertyuiop', 'zzzzzz', '']) {
          expect(await dict.lookup(w), isNull, reason: w);
        }
      });

      test('lemmas() maps inflections to lemmas in one round trip', () async {
        final m = await dict.lemmas(['running', 'mice', 'xyzzyq', 'geese']);
        expect(m['running'], contains('run'));
        expect(m['mice'], contains('mouse'));
        expect(m['geese'], contains('goose'));
        expect(m['xyzzyq'], isEmpty);
      });

      test('lookup latency over 1,000 random words (budget: p95 ≤ 50 ms)', () async {
        final rnd = Random(622);
        final sample = [
          for (var i = 0; i < 1000; i++)
            lemmaList[rnd.nextInt(lemmaList.length)],
        ];
        await dict.lookup('warm'); // first call opens statements
        final times = <Duration>[];
        for (final w in sample) {
          final sw = Stopwatch()..start();
          await dict.lookup(w);
          times.add(sw.elapsed);
        }
        times.sort();
        print(
          'REAL lookup n=1000 p50=${_percentile(times, .5).toStringAsFixed(2)} ms '
          'p95=${_percentile(times, .95).toStringAsFixed(2)} ms '
          'p99=${_percentile(times, .99).toStringAsFixed(2)} ms '
          'max=${_ms(times.last).toStringAsFixed(2)} ms',
        );
        expect(_percentile(times, .95), lessThanOrEqualTo(50));

        // Inflected forms take the longer morphy route.
        final inflected = [for (final w in sample.take(500)) '${w}s'];
        final t2 = <Duration>[];
        for (final w in inflected) {
          final sw = Stopwatch()..start();
          await dict.lookup(w);
          t2.add(sw.elapsed);
        }
        t2.sort();
        print(
          'REAL lookup(+s) n=500 p50=${_percentile(t2, .5).toStringAsFixed(2)} ms '
          'p95=${_percentile(t2, .95).toStringAsFixed(2)} ms',
        );
        expect(_percentile(t2, .95), lessThanOrEqualTo(50));
      });

      test('lemmas for 500 words, and the isolate round trip', () async {
        final rnd = Random(623);
        final five = [
          for (var i = 0; i < 500; i++)
            lemmaList[rnd.nextInt(lemmaList.length)],
        ];
        final sw = Stopwatch()..start();
        final m = await dict.lemmas(five);
        sw.stop();
        print(
          'REAL lemmas(500) ${_ms(sw.elapsed).toStringAsFixed(1)} ms '
          '(${m.length} distinct)',
        );
        expect(m.values.every((s) => s.isNotEmpty), isTrue);
        expect(_ms(sw.elapsed), lessThan(500));

        // The hop to the worker isolate and back, with nothing to look up.
        final hops = <Duration>[];
        for (var i = 0; i < 300; i++) {
          final h = Stopwatch()..start();
          await dict.lemmas(const []);
          hops.add(h.elapsed);
        }
        hops.sort();
        print(
          'REAL isolate hop n=300 p50=${_percentile(hops, .5).toStringAsFixed(3)} ms '
          'p95=${_percentile(hops, .95).toStringAsFixed(3)} ms',
        );
      });
    },
  );
}
