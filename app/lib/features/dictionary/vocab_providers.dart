import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';

/// The cards saved from one book, newest first.
final bookVocabProvider = StreamProvider.autoDispose
    .family<List<VocabCard>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.vocab.watchBook(bookId);
    });
