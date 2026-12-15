/// WordNet access: offline dictionary and thesaurus with lemmatisation (docs/modules/dictionary.md).
library;

export 'src/dictionary/models.dart';
export 'src/dictionary/wordnet_dictionary.dart' show WordNetDictionary;
export 'src/text/text.dart' show sentenceAround, wordSpans, maxSentenceLength;
export 'src/store/dictionary_store.dart'
    show DictionaryStore, FileDictionaryStore, isWordNetDb;
export 'src/store/manifest.dart';
export 'src/store/status.dart';

/// Kept from the package skeleton.
const String dictionaryPackageName = 'dictionary';
