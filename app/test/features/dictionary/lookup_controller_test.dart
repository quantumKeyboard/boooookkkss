import 'package:boooookkkss/features/dictionary/lookup_controller.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Dict implements Dictionary {
  final calls = <String>[];
  final entries = <String, Entry>{};
  Object? failWith;

  @override
  Future<Entry?> lookup(String word) async {
    calls.add(word);
    if (failWith != null) throw failWith!;
    return entries[word];
  }

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<void> close() async {}
}

Entry entry(String word) => Entry(
  word: word,
  queried: word,
  senses: [
    Sense(
      lemma: word,
      pos: PartOfSpeech.noun,
      gloss: 'g of $word',
      examples: const [],
      synonyms: const [],
      antonyms: const [],
    ),
  ],
);

void main() {
  late _Dict dict;
  late LookupController c;
  var installs = 0;
  Object? installError;

  setUp(() {
    dict = _Dict()
      ..entries['run'] = entry('run')
      ..entries['sprint'] = entry('sprint');
    installs = 0;
    installError = null;
    c = LookupController(
      word: 'run',
      install: () async {
        installs++;
        if (installError != null) throw installError!;
      },
    );
  });
  tearDown(() => c.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('loading until the status and dictionary are known', () {
    expect(c.state, isA<LookupLoading>());
    expect((c.state as LookupLoading).word, 'run');
  });

  test('a dictionary found: loading then the entry', () async {
    c.attachDictionary(dict);
    expect(c.state, isA<LookupLoading>());
    await settle();
    expect((c.state as LookupFound).entry.word, 'run');
    expect(dict.calls, ['run']);
  });

  test('an unknown word is NoEntry, not an error', () async {
    c.lookup('zzyzx');
    c.attachDictionary(dict);
    await settle();
    expect(c.state, isA<LookupNoEntry>());
    expect((c.state as LookupNoEntry).word, 'zzyzx');
  });

  test('not installed, downloading and failed come from the status', () {
    c.attachDictionary(null);
    c.attachStatus(const NotInstalled());
    expect(c.state, isA<LookupNotInstalled>());
    c.attachStatus(const Downloading(5, 10));
    final d = c.state as LookupDownloading;
    expect(d.fraction, 0.5);
    c.attachStatus(const Downloading(5, null));
    expect((c.state as LookupDownloading).fraction, isNull);
    c.attachStatus(const Failed('checksum', 'sha mismatch'));
    expect((c.state as LookupFailed).reason, 'checksum');
  });

  test(
    'the pending word is looked up as soon as the dictionary arrives',
    () async {
      c.attachStatus(const NotInstalled());
      expect(c.state, isA<LookupNotInstalled>());
      c.attachStatus(const Ready('/x', bundled: false));
      expect(c.state, isA<LookupLoading>());
      c.attachDictionary(dict);
      await settle();
      expect(c.state, isA<LookupFound>());
    },
  );

  test(
    'download calls the installer; a failure is left to the status',
    () async {
      c.attachStatus(const NotInstalled());
      await c.download();
      expect(installs, 1);
      installError = const DictionaryDownloadFailed('network', 'offline');
      await c.download();
      expect(installs, 2); // no throw
    },
  );

  test('looking up a synonym keeps a trail; back returns', () async {
    c.attachDictionary(dict);
    await settle();
    expect(c.canGoBack, isFalse);
    c.lookup('sprint');
    expect(c.word, 'sprint');
    expect(c.canGoBack, isTrue);
    expect(c.state, isA<LookupLoading>());
    await settle();
    expect((c.state as LookupFound).entry.word, 'sprint');
    c.back();
    await settle();
    expect(c.word, 'run');
    expect((c.state as LookupFound).entry.word, 'run');
    expect(c.canGoBack, isFalse);
    c.back(); // nothing to go back to
    expect(c.word, 'run');
  });

  test(
    'a slow answer for an older word never replaces the current one',
    () async {
      c.attachDictionary(dict);
      c.lookup('sprint');
      c.lookup('run');
      await settle();
      await settle();
      expect(c.word, 'run');
      expect((c.state as LookupFound).entry.word, 'run');
    },
  );

  test('a lookup that throws is a failure, not a crash', () async {
    dict.failWith = StateError('closed');
    c.attachDictionary(dict);
    await settle();
    expect(c.state, isA<LookupFailed>());
    expect((c.state as LookupFailed).reason, 'lookup');
  });

  test('losing the dictionary goes back to the status', () async {
    c.attachDictionary(dict);
    await settle();
    c.attachDictionary(null);
    c.attachStatus(const NotInstalled());
    expect(c.state, isA<LookupNotInstalled>());
  });

  test('no notifications after dispose', () async {
    c.attachDictionary(dict);
    c.dispose();
    await settle(); // the pending lookup finishes into a disposed controller: no error
  });
}
