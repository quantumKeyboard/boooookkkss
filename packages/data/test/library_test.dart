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

  group('remove (T727)', () {
    Future<String> seed() async {
      final book = await db.library.upsertIndexed(
        _b('h1', root: root.id, title: 'Emma'),
      );
      final coll = await db.collections.create('Favourites');
      await db.collections.add(coll.id, book.id);
      final tag = await db.tags.create('classic');
      await db.tags.attach(tag.id, book.id);
      await db.annotations.add(
        bookId: book.id,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: book.id, chapter: 0, offset: 1),
          end: Anchor(bookId: book.id, chapter: 0, offset: 5),
        ),
      );
      return book.id;
    }

    test('leaves the library, keeps notes and progress by default', () async {
      final id = await seed();
      await db.books.remove(id);
      expect(await db.library.watchEntries().first, isEmpty);
      expect(await db.annotations.watchBook(id).first, hasLength(1));
      expect(await db.library.watchEntries().first, isEmpty);
    });

    test('alsoNotes tombstones its annotations and sessions too', () async {
      final id = await seed();
      await db.sessions.save(
        ReadingSession(
          id: 's',
          bookId: id,
          deviceId: 'd',
          startedAt: DateTime.utc(2026, 1, 1),
          endedAt: DateTime.utc(2026, 1, 1, 1),
          activeSeconds: 60,
          charsRead: 10,
        ),
      );
      await db.books.remove(id, alsoNotes: true);
      expect(await db.annotations.watchBook(id).first, isEmpty);
      expect(await db.sessions.watchBook(id).first, isEmpty);
    });

    test('a rescan that finds the file again does not bring it back', () async {
      final id = await seed();
      await db.books.remove(id);
      await db.library.upsertIndexed(_b('h1', root: root.id, title: 'Emma'));
      await db.library.touchFile(
        bookId: id,
        localPath: '/lib/a.epub',
        shelfPath: '',
        sizeBytes: 100,
        mtimeMs: 2,
        rootId: root.id,
      );
      expect(await db.library.watchEntries().first, isEmpty);
    });

    test('opening the file again (ensureOpened) brings it back', () async {
      final id = await seed();
      await db.books.remove(id);
      final again = await db.books.ensureOpened(
        partialHash: 'h1',
        format: BookFormat.epub,
        localPath: '/lib/a.epub',
        sizeBytes: 100,
      );
      expect(again.id, id);
      expect(await db.library.watchEntries().first, hasLength(1));
    });

    test('drops the device-local derived rows', () async {
      final id = await seed();
      await db.chapterLengths.save(
        id,
        ChapterLengths([10, 20]),
        complete: true,
      );
      await db.books.remove(id);
      expect(await db.chapterLengths.get(id), isNull);
    });

    test('history survives: percents and titles still include it', () async {
      final id = await seed();
      await db.progress.save(
        BookProgress(
          anchor: Anchor(bookId: id, chapter: 2, offset: 0),
          percent: 1,
          updatedAt: DateTime.utc(2026, 2),
        ),
      );
      await db.books.remove(id);
      expect(await db.library.watchEntries().first, isEmpty);
      expect(await db.progress.watchAllPercents().first, [1.0]);
      expect(await db.books.watchTitles().first, {id: 'Emma'});
    });

    test('removing an unknown id is a no-op', () async {
      await db.books.remove('nope');
    });
  });
}
