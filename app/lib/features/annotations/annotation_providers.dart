import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common/pending_deletes.dart';
import '../notes/notes_settings.dart';
import '../reader/reader_providers.dart';
import 'export_target.dart';
import 'annotation_actions.dart' show readFullTexts;
import 'exporter.dart';

/// Annotations whose range touches one chapter of a book (lazy per chapter, DESIGN §8.3 rule 4).
final chapterAnnotationsProvider = StreamProvider.autoDispose
    .family<List<Annotation>, ({String bookId, int chapter})>((
      ref,
      key,
    ) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      final hidden = ref.watch(
        pendingDeletesProvider,
      ); // deleted, still undoable
      yield* db.annotations
          .watchChapter(key.bookId, key.chapter)
          .map(
            (l) => [
              for (final a in l)
                if (!hidden.contains(a.id)) a,
            ],
          );
    });

/// Every annotation of a book, in reading order.
final bookAnnotationsProvider = StreamProvider.autoDispose
    .family<List<Annotation>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      final hidden = ref.watch(
        pendingDeletesProvider,
      ); // deleted, still undoable
      yield* db.annotations
          .watchBook(bookId)
          .map(
            (l) => [
              for (final a in l)
                if (!hidden.contains(a.id)) a,
            ],
          );
    });

/// Loads books' outlines for location labels outside the reader: opens each book once (off the UI isolate, in the
/// engine) and keeps the result for the app's life (an outline never changes).
final outlineLoaderProvider = FutureProvider<OutlineLoader>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final engine = await ref.watch(readerEngineProvider.future);
  final cache =
      <String, Future<({List<OutlineItem> outline, bool fixedLayout})>>{};
  Future<({List<OutlineItem> outline, bool fixedLayout})> load(
    String bookId,
  ) async {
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
  }

  Future<({List<OutlineItem> outline, bool fixedLayout})> cached(
    String bookId,
  ) async {
    final pending = cache.putIfAbsent(bookId, () => load(bookId));
    try {
      return await pending;
    } catch (_) {
      // A failed open is tried again next time.
      if (identical(cache[bookId], pending)) cache.remove(bookId);
      rethrow;
    }
  }

  return cached;
});

/// A book's outline and whether it is fixed-layout, for location labels outside the reader.
final bookOutlineProvider = FutureProvider.autoDispose
    .family<({List<OutlineItem> outline, bool fixedLayout}), String>((
      ref,
      bookId,
    ) async {
      final load = await ref.watch(outlineLoaderProvider.future);
      return load(bookId);
    });

/// The notes folder's settings (with the one-time copy from Phase 5's keys).
final notesSettingsProvider = FutureProvider<NotesSettings>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return NotesSettings(db.settings);
});

/// The notes folder: a folder on disk (Windows), a SAF tree (Android).
final exportFolderProvider = FutureProvider<ExportFolder>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return defaultTargetPlatform == TargetPlatform.android
      ? SafExportFolder(settings: db.settings)
      : DesktopExportFolder(settings: db.settings);
});

final annotationExporterProvider = FutureProvider<AnnotationExporter>((
  ref,
) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final outline = await ref.watch(outlineLoaderProvider.future);
  final engine = await ref.watch(readerEngineProvider.future);
  return AnnotationExporter(
    db: db,
    outline: outline,
    fullText: (bookId, annotations) async {
      final path = await db.books.localPath(bookId);
      if (path == null) throw StateError('$bookId is not on this device');
      final doc = await engine.open(path);
      try {
        return await readFullTexts(doc, annotations);
      } finally {
        await doc.close();
      }
    },
  );
});
