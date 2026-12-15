import 'dart:async';

import 'package:boooookkkss/features/library/folder_source.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indexer/indexer.dart';

final class FakeIndexer implements LibraryIndexer {
  final scans = <String>[];
  final watched = <String>[];
  final unwatched = <String>[];
  final controller = StreamController<IndexEvent>.broadcast();

  @override
  Stream<IndexEvent> get events => controller.stream;

  @override
  Future<ScanReport> scan(WatchedRoot root) async {
    scans.add(root.id);
    return const ScanReport();
  }

  @override
  Future<List<ScanReport>> scanAll() async => const [];

  @override
  Future<void> watch(WatchedRoot root) async => watched.add(root.id);

  @override
  Future<void> unwatch(String rootId) async => unwatched.add(rootId);

  @override
  Future<void> dispose() async {}
}

final class FakeSource implements FolderSource {
  FakeSource(this.root);

  final WatchedRoot? root;
  final synced = <String>[];
  final released = <String>[];

  @override
  Future<WatchedRoot?> pick() async => root;

  @override
  Future<void> sync(WatchedRoot r) async => synced.add(r.id);

  @override
  Future<void> release(WatchedRoot r) async => released.add(r.id);
}

WatchedRoot _root(String id, String path) => WatchedRoot(
  id: id,
  kind: RootKind.folder,
  path: path,
  displayName: 'Books',
  addedAt: DateTime.utc(2026),
);

void main() {
  group('DesktopFolderSource', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.inMemory());
    tearDown(() => db.close());

    test('picking adds a root once, whatever the slashes', () async {
      var answer = r'D:\Books\Fiction';
      final source = DesktopFolderSource(
        library: db.library,
        pickDirectory: () async => answer,
      );
      final a = await source.pick();
      expect(a!.kind, RootKind.folder);
      expect(a.displayName, 'Fiction');
      answer = 'D:/Books/Fiction/';
      final b = await source.pick();
      expect(b!.id, a.id);
      expect(await db.library.roots(), hasLength(1));
    });

    test('cancelling picks nothing; release drops the root', () async {
      final source = DesktopFolderSource(
        library: db.library,
        pickDirectory: () async => null,
      );
      expect(await source.pick(), isNull);
      final root = await DesktopFolderSource(
        library: db.library,
        pickDirectory: () async => '/x/y',
      ).pick();
      await source.release(root!);
      expect(await db.library.roots(), isEmpty);
    });
  });

  group('providers', () {
    ProviderContainer container({
      List<ShelfCount> shelves = const [],
      FakeIndexer? indexer,
      FakeSource? source,
      AppDatabase? db,
    }) {
      final c = ProviderContainer(
        overrides: [
          shelfCountsProvider.overrideWith((ref) => Stream.value(shelves)),
          if (indexer != null)
            libraryIndexerProvider.overrideWith((ref) async => indexer),
          if (source != null)
            folderSourceProvider.overrideWith((ref) async => source),
          if (db != null) appDatabaseProvider.overrideWith((ref) async => db),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('shelves are titled, counted and sorted', () async {
      ShelfKey k(String p) =>
          ShelfKey(rootId: 'r', shelfPath: p, rootName: 'Books');
      final c = container(
        shelves: [
          ShelfCount(k('Poetry/Classics'), 2),
          ShelfCount(k('Fiction/Classics'), 3),
          ShelfCount(k('science'), 1),
          ShelfCount(k(''), 5),
        ],
      );
      c.listen(shelvesProvider, (_, _) {});
      await c.read(shelfCountsProvider.future);
      final shelves = c.read(shelvesProvider);
      expect(shelves.map((s) => s.title), [
        'Books',
        'Fiction / Classics',
        'Poetry / Classics',
        'science',
      ]);
      expect(shelves.map((s) => s.count), [5, 3, 2, 1]);
      expect(shelves.map((s) => s.id).toSet(), hasLength(4));
    });

    test('the filter combines and clears', () {
      final c = container();
      final f = c.read(libraryFilterProvider.notifier);
      expect(c.read(libraryFilterProvider).isEmpty, isTrue);
      f.selectShelf('r|A');
      f.selectTag('t1');
      expect(c.read(libraryFilterProvider).shelfId, 'r|A');
      expect(c.read(libraryFilterProvider).tagId, 't1');
      f.selectShelf(null);
      expect(c.read(libraryFilterProvider).shelfId, isNull);
      expect(c.read(libraryFilterProvider).tagId, 't1');
      f.clear();
      expect(c.read(libraryFilterProvider).isEmpty, isTrue);
    });

    test('addFolder syncs, scans and watches the new root', () async {
      final indexer = FakeIndexer();
      final source = FakeSource(_root('r1', '/books'));
      final c = container(indexer: indexer, source: source);
      final root = await c.read(libraryActionsProvider).addFolder();
      expect(root!.id, 'r1');
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(source.synced, ['r1']);
      expect(indexer.scans, ['r1']);
      expect(indexer.watched, ['r1']);
    });

    test('addFolder cancelled does nothing', () async {
      final indexer = FakeIndexer();
      final c = container(indexer: indexer, source: FakeSource(null));
      expect(await c.read(libraryActionsProvider).addFolder(), isNull);
      expect(indexer.scans, isEmpty);
    });

    test('startup scans and watches every stored root', () async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);
      final a = await db.library.addRoot(
        kind: RootKind.folder,
        path: '/a',
        displayName: 'A',
      );
      final b = await db.library.addRoot(
        kind: RootKind.folder,
        path: '/b',
        displayName: 'B',
      );
      final indexer = FakeIndexer();
      final source = FakeSource(null);
      final c = container(indexer: indexer, source: source, db: db);
      await c.read(libraryStartupProvider.future);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(indexer.scans, [a.id, b.id]);
      expect(indexer.watched, [a.id, b.id]);
      expect(source.synced, [a.id, b.id]);
    });

    test('removeRoot unwatches and releases', () async {
      final indexer = FakeIndexer();
      final source = FakeSource(null);
      final c = container(indexer: indexer, source: source);
      await c.read(libraryActionsProvider).removeRoot(_root('r1', '/x'));
      expect(indexer.unwatched, ['r1']);
      expect(source.released, ['r1']);
    });

    test(
      'removeRoot alsoBooks removes its books; booksIn counts them',
      () async {
        final db = AppDatabase.inMemory();
        addTearDown(db.close);
        final root = await db.library.addRoot(
          kind: RootKind.folder,
          path: '/x',
          displayName: 'X',
        );
        for (final h in ['h1', 'h2']) {
          await db.library.upsertIndexed(
            IndexedBook(
              partialHash: h,
              format: BookFormat.epub,
              localPath: '/x/$h.epub',
              sizeBytes: 1,
              mtimeMs: 1,
              rootId: root.id,
              shelfPath: '',
            ),
          );
        }
        final outside = await db.books.ensureOpened(
          partialHash: 'h3',
          format: BookFormat.epub,
          localPath: '/elsewhere/h3.epub',
          sizeBytes: 1,
        );
        final c = container(
          indexer: FakeIndexer(),
          source: FakeSource(null),
          db: db,
        );
        final actions = c.read(libraryActionsProvider);
        expect(await actions.booksIn(root), 2);
        await actions.removeRoot(root, alsoBooks: false);
        expect(await db.library.watchEntries().first, hasLength(3));

        final root2 = await db.library.addRoot(
          kind: RootKind.folder,
          path: '/y',
          displayName: 'Y',
        );
        await db.library.upsertIndexed(
          IndexedBook(
            partialHash: 'h4',
            format: BookFormat.epub,
            localPath: '/y/h4.epub',
            sizeBytes: 1,
            mtimeMs: 1,
            rootId: root2.id,
            shelfPath: '',
          ),
        );
        await actions.removeRoot(root2, alsoBooks: true);
        final left = await db.library.watchEntries().first;
        expect(left.map((e) => e.book.partialHash), isNot(contains('h4')));
        expect(left, hasLength(3));
        expect(left.any((e) => e.book.id == outside.id), isTrue);
      },
    );

    test('the scan status follows the indexer events', () async {
      final indexer = FakeIndexer();
      final c = container(indexer: indexer);
      final seen = <String?>[];
      c.listen(scanStatusProvider, (_, next) {
        if (next.hasValue) seen.add(next.value);
      });
      await c.read(libraryIndexerProvider.future);
      await Future<void>.delayed(Duration.zero);
      final root = _root('r', '/x');
      indexer.controller
        ..add(ScanStarted(root))
        ..add(ScanProgress(root, 3, 10))
        ..add(ScanFinished(root, const ScanReport()));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(seen, ['Looking for books…', 'Indexing 3 / 10', null]);
    });
  });
}
