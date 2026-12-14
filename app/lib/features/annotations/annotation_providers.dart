import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';

/// Annotations whose range touches one chapter of a book (lazy per chapter, DESIGN §8.3 rule 4).
final chapterAnnotationsProvider = StreamProvider.autoDispose
    .family<List<Annotation>, ({String bookId, int chapter})>((
      ref,
      key,
    ) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.annotations.watchChapter(key.bookId, key.chapter);
    });

/// Every annotation of a book, in reading order.
final bookAnnotationsProvider = StreamProvider.autoDispose
    .family<List<Annotation>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.annotations.watchBook(bookId);
    });
