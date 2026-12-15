import 'dart:io';
import 'dart:isolate';

import 'package:dictionary/builder.dart';
import 'package:dictionary/dictionary.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late Dictionary dict;

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('wn_lookup_');
    final db = File('${tmp.path}/wn.db');
    await buildWordNetDb(
      wordnetDict: Directory('test/data/dict'),
      output: db,
      licenseText: 'sample',
    );
    dict = await Dictionary.open(db);
  });
  tearDownAll(() async {
    await dict.close();
    tmp.deleteSync(recursive: true);
  });

  Set<String> lemmasOf(Entry e) => {for (final s in e.senses) s.lemma};

  group('lookup', () {
    test('running → run: the verb senses of run, with synonyms', () async {
      final e = (await dict.lookup('running'))!;
      expect(e.queried, 'running');
      expect(lemmasOf(e), {'running', 'run'});
      final runs = e.senses.where((s) => s.lemma == 'run').toList();
      expect(runs, hasLength(2));
      expect(runs.every((s) => s.pos == PartOfSpeech.verb), isTrue);
      expect(runs.first.gloss, startsWith('move fast by using'));
      expect(runs.first.examples, [
        "Don't run--you'll be out of breath",
        'The children ran to the store',
      ]);
      expect(runs[1].synonyms, ['operate']);
    });

    test('the queried form comes first when it is a lemma', () async {
      final e = (await dict.lookup('running'))!;
      expect(e.word, 'running');
      expect(e.senses.first.lemma, 'running');
      expect(e.senses.first.pos, PartOfSpeech.noun);
    });

    test('ran → run through the exception list', () async {
      final e = (await dict.lookup('ran'))!;
      expect(e.word, 'run');
      expect(e.queried, 'ran');
      expect(e.senses.map((s) => s.pos).toSet(), {PartOfSpeech.verb});
      expect(e.senses, hasLength(2));
    });

    test('irregular and regular inflections', () async {
      expect((await dict.lookup('mice'))!.word, 'mouse');
      expect((await dict.lookup('mice'))!.senses, hasLength(2));
      expect((await dict.lookup('parties'))!.word, 'party');
      expect((await dict.lookup('Boxes'))!.senses.map((s) => s.pos).toSet(), {
        PartOfSpeech.noun,
        PartOfSpeech.verb,
      });
      expect((await dict.lookup('studies'))!.word, 'study');
      expect((await dict.lookup('was'))!.word, 'be');
      expect((await dict.lookup('geese'))!.word, 'goose');
    });

    test('better → good (adjective) and well (adverb)', () async {
      final e = (await dict.lookup('better'))!;
      expect(e.word, 'good');
      expect(lemmasOf(e), {'good', 'well'});
      expect(e.senses.map((s) => s.pos), [
        PartOfSpeech.adjective,
        PartOfSpeech.adverb,
      ]);
    });

    test(
      'senses come in WordNet rank order, synonyms in synset order',
      () async {
        final e = (await dict.lookup('party'))!;
        expect(e.senses.first.gloss, startsWith('a group of people gathered'));
        expect(e.senses.first.synonyms, ['social gathering', 'social affair']);
        expect(e.senses[1].gloss, startsWith('an organization to gain'));
        expect(e.senses[1].synonyms, isEmpty);
      },
    );

    test('parts of speech are ordered noun, verb, adjective, adverb', () async {
      final e = (await dict.lookup('good'))!;
      expect(e.senses.map((s) => s.pos), [
        PartOfSpeech.noun,
        PartOfSpeech.adjective,
      ]);
    });

    test('antonyms are lexical, per sense', () async {
      expect((await dict.lookup('good'))!.senses[1].antonyms, ['bad']);
      expect((await dict.lookup('good'))!.senses[0].antonyms, isEmpty);
      expect((await dict.lookup('happy'))!.senses.single.antonyms, ['unhappy']);
      expect((await dict.lookup('well'))!.senses.single.antonyms, ['badly']);
    });

    test(
      'normalisation: case, punctuation, underscores, curly apostrophes',
      () async {
        expect((await dict.lookup('  Running! '))!.queried, 'running');
        expect((await dict.lookup('“Mice,”'))!.word, 'mouse');
        expect((await dict.lookup('Ice_Cream'))!.word, 'ice cream');
        expect((await dict.lookup('ice   cream'))!.word, 'ice cream');
        expect((await dict.lookup('ice creams'))!.word, 'ice cream');
        expect((await dict.lookup('Lord’s Day'))!.word, "lord's day");
        expect((await dict.lookup('SUNDAY'))!.senses.single.synonyms, [
          "lord's day",
        ]);
      },
    );

    test('unknown or empty words are null', () async {
      expect(await dict.lookup('zzyzx'), isNull);
      expect(await dict.lookup(''), isNull);
      expect(await dict.lookup('  ...  '), isNull);
      expect(await dict.lookup('日本語'), isNull);
    });

    test('50 parallel lookups all answer', () async {
      final words = ['running', 'ran', 'mice', 'parties', 'boxes', 'nope'];
      final results = await Future.wait([
        for (var i = 0; i < 50; i++) dict.lookup(words[i % words.length]),
      ]);
      expect(results.where((e) => e == null), hasLength(8));
      expect(results[1]!.word, 'run');
      expect(results[2]!.word, 'mouse');
    });
  });

  group('lemmas', () {
    test('one round trip for many words', () async {
      final m = await dict.lemmas([
        'running',
        'ran',
        'mice',
        'xyzzy',
        'Boxes',
        'running',
      ]);
      expect(m, {
        'running': {'running', 'run'},
        'ran': {'run'},
        'mice': {'mouse'},
        'xyzzy': <String>{},
        'Boxes': {'box'},
      });
    });

    test('empty input gives an empty map', () async {
      expect(await dict.lemmas(const []), isEmpty);
    });
  });

  group('the database file', () {
    test('a missing file is DictionaryUnavailable', () async {
      await expectLater(
        Dictionary.open(File('${tmp.path}/nope.db')),
        throwsA(isA<DictionaryUnavailable>()),
      );
    });

    test(
      'a file that is not a WordNet database is DictionaryUnavailable',
      () async {
        final junk = File('${tmp.path}/junk.db')
          ..writeAsStringSync('not sqlite');
        await expectLater(
          Dictionary.open(junk),
          throwsA(isA<DictionaryUnavailable>()),
        );
      },
    );
  });

  group('isolation and lifetime', () {
    test('queries run in the worker isolate, not the caller', () async {
      final name = await (dict as WordNetDictionary).workerIsolateName();
      expect(name, 'wordnet-dictionary');
      expect(Isolate.current.debugName, isNot(name));
    });

    test('after close, lookups throw and close is idempotent', () async {
      final db = File('${tmp.path}/wn.db');
      final d = await Dictionary.open(db);
      expect((await d.lookup('mice'))!.word, 'mouse');
      await d.close();
      await d.close();
      await expectLater(d.lookup('mice'), throwsA(isA<StateError>()));
      await expectLater(d.lemmas(['mice']), throwsA(isA<StateError>()));
    });
  });
}
