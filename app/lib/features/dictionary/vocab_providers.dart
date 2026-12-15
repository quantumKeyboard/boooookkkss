import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';
import 'dictionary_providers.dart';
import 'vocab_underlines.dart';

/// The cards saved from one book, newest first.
final bookVocabProvider = StreamProvider.autoDispose
    .family<List<VocabCard>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.vocab.watchBook(bookId);
    });

/// Lower-case lemmas and surface forms of every saved word: what the reader underlines.
final savedFormsProvider = StreamProvider.autoDispose<Set<String>>((
  ref,
) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.vocab.watchSavedForms();
});

/// Asks the open dictionary for lemmas, for the underlines; null while there is no dictionary.
final lemmaResolverProvider = Provider<LemmaResolver?>((ref) {
  final dictionary = ref.watch(dictionaryProvider).value;
  return dictionary == null ? null : LemmaResolver(dictionary);
});
