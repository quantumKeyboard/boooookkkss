// The real WordNet database inside the real Windows bundle: the dictionary provider finds the bundled copy next to the
// executable and answers "running" with the verb senses of "run". Skipped when the database was not built into the
// bundle (dart run tool/build_wordnet_db.dart --download --out app/windows/wordnet/wordnet-3.0.db) or off Windows.
//
//   cd app && flutter test integration_test/dictionary_bundle_test.dart -d windows
import 'dart:io';

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final bundled = bundledDictionaryFile();
  final present = bundled != null && bundled.existsSync();

  test(
    'the bundled WordNet answers running → run',
    () async {
      final scratch = Directory.systemTemp.createTempSync('bk_dict_');
      final container = ProviderContainer(
        overrides: [appSupportDirProvider.overrideWith((ref) => scratch.path)],
      );
      addTearDown(() {
        container.dispose();
        scratch.deleteSync(recursive: true);
      });
      container.listen(dictionaryProvider, (_, _) {});
      container.listen(dictionaryStatusProvider, (_, _) {});

      final dictionary = await container.read(dictionaryProvider.future);
      expect(dictionary, isNotNull, reason: 'the bundled database is found');
      final status = await container.read(dictionaryStatusProvider.future);
      expect(status, isA<Ready>());
      expect((status as Ready).bundled, isTrue);

      final e = (await dictionary!.lookup('running'))!;
      expect(
        e.senses.any((s) => s.lemma == 'run' && s.pos == PartOfSpeech.verb),
        isTrue,
      );
      expect((await dictionary.lookup('mice'))!.word, 'mouse');
      expect((await dictionary.lemmas(['ran']))['ran'], contains('run'));
    },
    skip: !Platform.isWindows || !present
        ? 'needs the Windows bundle with the database'
        : false,
  );
}
