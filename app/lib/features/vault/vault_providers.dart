import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../library/library_providers.dart';
import '../reader/reader_providers.dart';
import 'vault_logic.dart';

/// The two sections of the Vault.
enum VaultSection { words, notes }

final vaultSectionProvider =
    NotifierProvider<VaultSectionNotifier, VaultSection>(
      VaultSectionNotifier.new,
    );

class VaultSectionNotifier extends Notifier<VaultSection> {
  @override
  VaultSection build() => VaultSection.words;

  void set(VaultSection s) => state = s;
}

/// The Words section's search text.
final vaultQueryProvider = NotifierProvider<VaultQueryNotifier, String>(
  VaultQueryNotifier.new,
);

class VaultQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void set(String q) => state = q;
}

/// The book the Words section is filtered to (null: every book). Book detail's "Vocab from this book" sets it.
final vaultBookFilterProvider =
    NotifierProvider<VaultBookFilterNotifier, String?>(
      VaultBookFilterNotifier.new,
    );

class VaultBookFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? bookId) => state = bookId;
}

/// Every saved word, newest first.
final allVocabProvider = StreamProvider.autoDispose<List<VocabCard>>((
  ref,
) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.vocab.watchAll();
});

/// Book id → title, for the books of this library.
final bookTitlesProvider = Provider.autoDispose<Map<String, String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  return {for (final e in entries) e.book.id: e.book.title ?? 'Untitled'};
});

/// Books whose files are on this device (a saved word's "Open in book" needs one).
final localBookIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  return {
    for (final e in entries)
      if (e.presence == BookPresence.local) e.book.id,
  };
});

/// The cards the Words section shows: [allVocabProvider] through the search and the book filter.
final visibleVocabProvider = Provider.autoDispose<List<VocabCard>>((ref) {
  final cards = ref.watch(allVocabProvider).value ?? const [];
  return filterCards(
    cards,
    query: ref.watch(vaultQueryProvider),
    bookId: ref.watch(vaultBookFilterProvider),
    titles: ref.watch(bookTitlesProvider),
  );
});
