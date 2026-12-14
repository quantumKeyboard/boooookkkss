import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:test/test.dart';

IndexedBook _b(
  String hash, {
  String root = 'r',
  String shelf = '',
  String path = '/lib/a.epub',
  String? title,
  String? author,
  String? cover,
  int? color,
  int mtime = 1,
}) => IndexedBook(
  partialHash: hash,
  format: BookFormat.epub,
  localPath: path,
  sizeBytes: 100,
  mtimeMs: mtime,
  rootId: root,
  shelfPath: shelf,
  title: title,
  author: author,
  coverPath: cover,
  dominantColor: color,
);

void main() {
  late AppDatabase db;
  late WatchedRoot root;

  setUp(() async {
    db = AppDatabase.inMemory();
    root = await db.library.addRoot(
      kind: RootKind.folder,
      path: '/lib',
      displayName: 'Library',
    );
  });
  tearDown(() => db.close());

  group('roots', () {
    test('add, list, watch, remove', () async {
      expect(await db.library.roots(), [root]);
      expect((await db.library.watchRoots().first).single.id, root.id);
      await db.library.upsertIndexed(_b('h1', root: root.id));
      await db.library.removeRoot(root.id);
      expect(await db.library.roots(), isEmpty);
      final files = await db.library.fileByHash('h1');
      expect(files!.presence, BookPresence.cloud);
      expect((await db.library.watchEntries().first).single.rootId, isNull);
    });
  });

  group('upsertIndexed', () {
    test('new hash gets a UUIDv7 and a file row', () async {
      final b = await db.library.upsertIndexed(
        _b(
          'h1',
          root: root.id,
          shelf: 'Fiction',
          title: 'Emma',
          cover: 'h1.jpg',
          color: 0xFF112233,
        ),
      );
      expect(b.id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7')));
      expect(b.shelfPath, 'Fiction');
      expect(b.coverPath, 'h1.jpg');
      expect(b.dominantColor, 0xFF112233);
      final files = await db.library.filesOfRoot(root.id);
      expect(files.single.localPath, '/lib/a.epub');
      expect(files.single.hasCover, isTrue);
      expect(files.single.presence, BookPresence.local);
      expect(files.single.mtimeMs, 1);
    });

    test('a move keeps the id and updates the shelf and path', () async {
      final a = await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'Fiction', title: 'Emma'),
      );
      final moved = await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'Poetry', path: '/lib/Poetry/a.epub'),
      );
      expect(moved.id, a.id);
      expect(moved.shelfPath, 'Poetry');
      expect(moved.title, 'Emma'); // not erased by a null
      expect(
        (await db.library.filesOfRoot(root.id)).single.localPath,
        '/lib/Poetry/a.epub',
      );
    });

    test('title and author fill only a stored null', () async {
      await db.library.upsertIndexed(_b('h1', root: root.id, title: 'Emma'));
      final b = await db.library.upsertIndexed(
        _b('h1', root: root.id, title: 'Other', author: 'Austen'),
      );
      expect(b.title, 'Emma');
      expect(b.author, 'Austen');
    });

    test('a picker-opened book is adopted by its root', () async {
      final opened = await db.books.ensureOpened(
        partialHash: 'h1',
        format: BookFormat.epub,
        localPath: '/tmp/x.epub',
        sizeBytes: 100,
        title: 'Emma',
      );
      final b = await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'Fiction'),
      );
      expect(b.id, opened.id);
      expect(b.lastOpenedAt, isNotNull);
    });

    test('opening a root book from a picked copy keeps its place', () async {
      final b = await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'F', path: '/lib/F/a.epub'),
      );
      final again = await db.books.ensureOpened(
        partialHash: 'h1',
        format: BookFormat.epub,
        localPath: '/downloads/copy.epub',
        sizeBytes: 100,
      );
      expect(again.id, b.id);
      expect(await db.books.localPath(b.id), '/lib/F/a.epub');
      expect((await db.library.watchEntries().first).single.rootId, root.id);
    });

    test('markGone and touchFile', () async {
      final b = await db.library.upsertIndexed(_b('h1', root: root.id));
      await db.library.markGone([b.id]);
      expect(
        (await db.library.filesOfRoot(root.id)).single.presence,
        BookPresence.cloud,
      );
      await db.library.touchFile(
        bookId: b.id,
        localPath: '/lib/z/a.epub',
        shelfPath: 'z',
        sizeBytes: 100,
        mtimeMs: 9,
        rootId: root.id,
      );
      final f = (await db.library.filesOfRoot(root.id)).single;
      expect(f.presence, BookPresence.local);
      expect(f.localPath, '/lib/z/a.epub');
      expect((await db.books.byId(b.id))!.shelfPath, 'z');
    });

    test('fileByHash finds it in any root', () async {
      await db.library.upsertIndexed(_b('h1', root: root.id));
      expect((await db.library.fileByHash('h1'))!.partialHash, 'h1');
      expect(await db.library.fileByHash('nope'), isNull);
    });
  });

  group('watchEntries and watchShelves', () {
    test('entries carry progress, presence, tags and collections', () async {
      final a = await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'F'),
      );
      final c = await db.library.upsertIndexed(
        _b('h2', root: root.id, shelf: 'F', path: '/lib/b.epub'),
      );
      await db.progress.save(
        BookProgress(
          anchor: Anchor(bookId: a.id, chapter: 1, offset: 5),
          percent: 0.4,
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
      );
      final tag = await db.tags.create('sci-fi');
      await db.tags.attach(tag.id, a.id);
      final col = await db.collections.create('Favourites');
      await db.collections.add(col.id, a.id);
      await db.library.markGone([c.id]);

      final entries = {
        for (final e in await db.library.watchEntries().first) e.book.id: e,
      };
      expect(entries[a.id]!.percent, 0.4);
      expect(entries[a.id]!.inProgress, isTrue);
      expect(entries[a.id]!.lastReadAt, DateTime.utc(2026, 1, 2));
      expect(entries[a.id]!.tagIds, {tag.id});
      expect(entries[a.id]!.collectionIds, {col.id});
      expect(entries[a.id]!.rootId, root.id);
      expect(entries[c.id]!.presence, BookPresence.cloud);
      expect(entries[c.id]!.percent, isNull);
      expect(entries[c.id]!.tagIds, isEmpty);
    });

    test('the stream re-emits when something changes', () async {
      final emissions = <int>[];
      final sub = db.library.watchEntries().listen(
        (e) => emissions.add(e.length),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await db.library.upsertIndexed(_b('h1', root: root.id));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(emissions, containsAllInOrder([0, 1]));
    });

    test('shelves are counted per root and folder', () async {
      await db.library.upsertIndexed(
        _b('h1', root: root.id, shelf: 'F', path: '/lib/F/1'),
      );
      await db.library.upsertIndexed(
        _b('h2', root: root.id, shelf: 'F', path: '/lib/F/2'),
      );
      await db.library.upsertIndexed(
        _b('h3', root: root.id, shelf: '', path: '/lib/3'),
      );
      final shelves = await db.library.watchShelves().first;
      expect(shelves, hasLength(2));
      final f = shelves.firstWhere((s) => s.shelf.shelfPath == 'F');
      expect(f.count, 2);
      expect(f.shelf.rootName, 'Library');
      expect(shelves.firstWhere((s) => s.shelf.shelfPath == '').count, 1);
    });
  });

  group('collections', () {
    test('create, rename, add, remove, delete', () async {
      final a = await db.library.upsertIndexed(_b('h1', root: root.id));
      final col = await db.collections.create('Zed');
      final other = await db.collections.create('alpha');
      expect((await db.collections.watchAll().first).map((c) => c.name), [
        'alpha',
        'Zed',
      ]);
      await db.collections.rename(col.id, 'Beta');
      await db.collections.add(col.id, a.id);
      await db.collections.add(col.id, a.id); // idempotent
      Future<Set<String>> ids() async =>
          (await db.library.watchEntries().first).single.collectionIds;
      expect(await ids(), {col.id});
      await db.collections.remove(col.id, a.id);
      expect(await ids(), isEmpty);
      await db.collections.add(col.id, a.id); // comes back
      expect(await ids(), {col.id});
      await db.collections.delete(col.id);
      expect(await ids(), isEmpty);
      expect((await db.collections.watchAll().first).map((c) => c.id), [
        other.id,
      ]);
    });
  });

  group('tags', () {
    test('create is case-insensitive, attach, detach, delete', () async {
      final a = await db.library.upsertIndexed(_b('h1', root: root.id));
      final t = await db.tags.create('Sci-Fi');
      expect((await db.tags.create('sci-fi')).id, t.id);
      await db.tags.attach(t.id, a.id);
      await db.tags.attach(t.id, a.id);
      Future<Set<String>> ids() async =>
          (await db.library.watchEntries().first).single.tagIds;
      expect(await ids(), {t.id});
      await db.tags.detach(t.id, a.id);
      expect(await ids(), isEmpty);
      await db.tags.attach(t.id, a.id);
      await db.tags.delete(t.id);
      expect(await ids(), isEmpty);
      expect(await db.tags.watchAll().first, isEmpty);
      final again = await db.tags.create('sci-fi'); // resurrects
      expect(again.id, t.id);
      expect(await db.tags.watchAll().first, hasLength(1));
    });
  });
}
