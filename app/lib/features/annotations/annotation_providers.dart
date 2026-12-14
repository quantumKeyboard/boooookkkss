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

/// A book's outline and whether it is fixed-layout, for location labels outside the reader (opens the book briefly).
final bookOutlineProvider = FutureProvider.autoDispose
    .family<({List<OutlineItem> outline, bool fixedLayout}), String>((
      ref,
      bookId,
    ) async {
      final db = await ref.watch(appDatabaseProvider.future);
      final engine = await ref.watch(readerEngineProvider.future);
      final path = await db.books.localPath(bookId);
      if (path == null) {
        return (outline: const <OutlineItem>[], fixedLayout: false);
      }
      final doc = await engine.open(path);
      try {
        return (
          outline: await doc.outline(bookId: bookId),
          fixedLayout: !doc.info.reflowable,
        );
      } finally {
        await doc.close();
      }
    });
