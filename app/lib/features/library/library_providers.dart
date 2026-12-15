import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:indexer/indexer.dart';

import '../reader/reader_providers.dart';
import 'android_folder_source.dart';
import 'folder_source.dart';
import '../common/pending_deletes.dart';

/// Where cover thumbnails live: `<app support>/covers`.
final coversDirProvider = FutureProvider<String>(
  (ref) async => '${await ref.watch(appSupportDirProvider.future)}/covers',
);

/// The library indexer, running for the app's lifetime.
final libraryIndexerProvider = FutureProvider<LibraryIndexer>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final coversDir = await ref.watch(coversDirProvider.future);
  final indexer = await LibraryIndexer.start(
    library: db.library,
    coversDir: coversDir,
  );
  ref.onDispose(indexer.dispose);
  return indexer;
});

/// The platform's way to add a folder: SAF + a mirror on Android, the directory picker elsewhere.
final folderSourceProvider = FutureProvider<FolderSource>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  if (defaultTargetPlatform == TargetPlatform.android) {
    return AndroidFolderSource(
      library: db.library,
      supportDir: await ref.watch(appSupportDirProvider.future),
    );
  }
  return DesktopFolderSource(library: db.library);
});

final watchedRootsProvider = StreamProvider<List<WatchedRoot>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.library.watchRoots();
});

/// Every book with its progress, presence and tag/collection ids.
final libraryEntriesProvider = StreamProvider<List<LibraryEntry>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final hidden = ref.watch(pendingDeletesProvider); // removed, still undoable
  yield* db.library.watchEntries().map(
    (l) => [
      for (final e in l)
        if (!hidden.contains(e.book.id)) e,
    ],
  );
});

final shelfCountsProvider = StreamProvider<List<ShelfCount>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.library.watchShelves();
});

final collectionsProvider = StreamProvider<List<Collection>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  yield* db.collections.watchAll().map(
    (l) => [
      for (final c in l)
        if (!hidden.contains(c.id)) c,
    ],
  );
});

final tagsProvider = StreamProvider<List<Tag>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  yield* db.tags.watchAll().map(
    (l) => [
      for (final t in l)
        if (!hidden.contains(t.id)) t,
    ],
  );
});

/// A shelf as the sidebar and the Library show it.
@immutable
final class ShelfView {
  const ShelfView(this.key, this.title, this.count);

  final ShelfKey key;

  /// The folder's name, or "Fiction / Classics" where two shelves share it.
  final String title;
  final int count;

  /// A string that names the shelf in a route query.
  String get id => '${key.rootId}|${key.shelfPath}';

  @override
  bool operator ==(Object other) =>
      other is ShelfView &&
      other.key == key &&
      other.title == title &&
      other.count == count;

  @override
  int get hashCode => Object.hash(key, title, count);
}

/// The shelves with titles, sorted by title.
final shelvesProvider = Provider<List<ShelfView>>((ref) {
  final counts = ref.watch(shelfCountsProvider).value ?? const [];
  final titles = shelfTitles([for (final c in counts) c.shelf]);
  final views = [
    for (final c in counts) ShelfView(c.shelf, titles[c.shelf]!, c.count),
  ]..sort((a, b) => compareShelfTitles(a.title, b.title));
  return views;
});

/// What narrows the Library: one shelf, one tag, one collection (any may be combined).
@immutable
final class LibraryFilterState {
  const LibraryFilterState({this.shelfId, this.tagId, this.collectionId});

  final String? shelfId;
  final String? tagId;
  final String? collectionId;

  bool get isEmpty => shelfId == null && tagId == null && collectionId == null;

  LibraryFilterState copyWith({
    Object? shelfId = _keep,
    Object? tagId = _keep,
    Object? collectionId = _keep,
  }) => LibraryFilterState(
    shelfId: identical(shelfId, _keep) ? this.shelfId : shelfId as String?,
    tagId: identical(tagId, _keep) ? this.tagId : tagId as String?,
    collectionId: identical(collectionId, _keep)
        ? this.collectionId
        : collectionId as String?,
  );

  static const _keep = Object();

  @override
  bool operator ==(Object other) =>
      other is LibraryFilterState &&
      other.shelfId == shelfId &&
      other.tagId == tagId &&
      other.collectionId == collectionId;

  @override
  int get hashCode => Object.hash(shelfId, tagId, collectionId);
}

final class LibraryFilter extends Notifier<LibraryFilterState> {
  @override
  LibraryFilterState build() => const LibraryFilterState();

  void selectShelf(String? id) => state = state.copyWith(shelfId: id);
  void selectTag(String? id) => state = state.copyWith(tagId: id);
  void selectCollection(String? id) => state = state.copyWith(collectionId: id);
  void clear() => state = const LibraryFilterState();
}

final libraryFilterProvider =
    NotifierProvider<LibraryFilter, LibraryFilterState>(LibraryFilter.new);

/// "Indexing 12 / 80" while a scan runs; null otherwise.
final scanStatusProvider = StreamProvider<String?>((ref) async* {
  final indexer = await ref.watch(libraryIndexerProvider.future);
  await for (final e in indexer.events) {
    yield switch (e) {
      ScanStarted() => 'Looking for books…',
      ScanProgress(:final done, :final total) when total > 0 =>
        'Indexing $done / $total',
      ScanProgress() => null,
      ScanFinished() => null,
    };
  }
});

/// Scans every root once and watches the desktop ones. The shell reads it so the library fills in from the
/// first frame; it finishes as soon as the scans are started.
final libraryStartupProvider = FutureProvider<void>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final indexer = await ref.watch(libraryIndexerProvider.future);
  final source = await ref.watch(folderSourceProvider.future);
  final roots = await db.library.roots();
  unawaited(() async {
    for (final root in roots) {
      try {
        await source.sync(root);
        await indexer.scan(root);
        if (root.kind == RootKind.folder) await indexer.watch(root);
      } on Object catch (e) {
        debugPrint('library: scanning ${root.path} failed: $e');
      }
    }
  }());
});

/// What the Library's buttons do.
final libraryActionsProvider = Provider<LibraryActions>(LibraryActions.new);

class LibraryActions {
  LibraryActions(this._ref);

  final Ref _ref;

  /// Add folder: asks for one, scans it and (plain folders) starts watching it. Null when cancelled.
  Future<WatchedRoot?> addFolder() async {
    final source = await _ref.read(folderSourceProvider.future);
    final root = await source.pick();
    if (root == null) return null;
    final indexer = await _ref.read(libraryIndexerProvider.future);
    unawaited(() async {
      try {
        await source.sync(root);
        await indexer.scan(root);
        if (root.kind == RootKind.folder) await indexer.watch(root);
      } on Object catch (e) {
        debugPrint('library: scanning ${root.path} failed: $e');
      }
    }());
    return root;
  }

  Future<void> rescanAll() async {
    final db = await _ref.read(appDatabaseProvider.future);
    final indexer = await _ref.read(libraryIndexerProvider.future);
    final source = await _ref.read(folderSourceProvider.future);
    for (final root in await db.library.roots()) {
      await source.sync(root);
      await indexer.scan(root);
    }
  }

  /// How many books the indexer found in [root].
  Future<int> booksIn(WatchedRoot root) async {
    final db = await _ref.read(appDatabaseProvider.future);
    return (await db.library.filesOfRoot(root.id)).length;
  }

  /// Stops watching [root]; its books stay as "not on this device", or with [alsoBooks] leave the library too (the
  /// owner's files are never touched).
  Future<void> removeRoot(WatchedRoot root, {bool alsoBooks = false}) async {
    final db = alsoBooks ? await _ref.read(appDatabaseProvider.future) : null;
    final ids = db == null
        ? const <String>[]
        : [for (final f in await db.library.filesOfRoot(root.id)) f.bookId];
    final indexer = await _ref.read(libraryIndexerProvider.future);
    final source = await _ref.read(folderSourceProvider.future);
    await indexer.unwatch(root.id);
    await source.release(root);
    for (final id in ids) {
      await db!.books.remove(id);
    }
  }
}

/// Which grid cover was opened last, `<sectionId>|<bookId>`: only that one carries the Hero tag, because a book
/// in progress appears twice (Currently Reading and its shelf).
final openingCoverProvider = NotifierProvider<OpeningCover, String?>(
  OpeningCover.new,
);

class OpeningCover extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String sectionId, String bookId) => state = '$sectionId|$bookId';
}
