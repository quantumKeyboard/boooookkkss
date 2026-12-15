import 'package:domain/domain.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'repos.dart';

int _nowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;
DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

BookFormat _format(String name) => BookFormat.values.firstWhere(
  (f) => f.name == name,
  orElse: () => BookFormat.unknown,
);

BookPresence _presence(String? name) => BookPresence.values.firstWhere(
  (p) => p.name == name,
  orElse: () => BookPresence.cloud,
);

WatchedRoot _root(WatchedRootRow r) => WatchedRoot(
  id: r.id,
  kind: RootKind.values.firstWhere(
    (k) => k.name == r.kind,
    orElse: () => RootKind.folder,
  ),
  path: r.path,
  uri: r.uri,
  displayName: r.displayName,
  addedAt: _utc(r.addedAt),
);

Set<String> _ids(String? csv) =>
    csv == null || csv.isEmpty ? const {} : csv.split(',').toSet();

final class DriftLibraryRepo implements LibraryRepo {
  DriftLibraryRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  @override
  Future<WatchedRoot> addRoot({
    required RootKind kind,
    required String path,
    String? uri,
    required String displayName,
  }) async {
    final id = const Uuid().v7();
    final now = _nowMs();
    await _db
        .into(_db.watchedRoots)
        .insert(
          WatchedRootsCompanion.insert(
            id: id,
            kind: kind.name,
            path: path,
            uri: Value(uri),
            displayName: displayName,
            addedAt: now,
          ),
        );
    return WatchedRoot(
      id: id,
      kind: kind,
      path: path,
      uri: uri,
      displayName: displayName,
      addedAt: _utc(now),
    );
  }

  @override
  Future<void> removeRoot(String rootId) => _db.transaction(() async {
    await (_db.update(
      _db.bookFiles,
    )..where((f) => f.rootId.equals(rootId))).write(
      const BookFilesCompanion(presence: Value('cloud'), rootId: Value(null)),
    );
    await (_db.delete(
      _db.watchedRoots,
    )..where((r) => r.id.equals(rootId))).go();
  });

  @override
  Stream<List<WatchedRoot>> watchRoots() {
    final q = _db.select(_db.watchedRoots)
      ..orderBy([(r) => OrderingTerm.asc(r.addedAt)]);
    return q.watch().map((rows) => [for (final r in rows) _root(r)]);
  }

  @override
  Future<List<WatchedRoot>> roots() async {
    final q = _db.select(_db.watchedRoots)
      ..orderBy([(r) => OrderingTerm.asc(r.addedAt)]);
    return [for (final r in await q.get()) _root(r)];
  }

  IndexedFile _indexedFile(BookFileRow f, BookRow b) => IndexedFile(
    bookId: b.id,
    partialHash: b.partialHash,
    localPath: f.localPath,
    sizeBytes: f.sizeBytes,
    mtimeMs: f.mtimeMs,
    presence: _presence(f.presence),
    hasCover: b.coverPath != null,
  );

  @override
  Future<List<IndexedFile>> filesOfRoot(String rootId) async {
    final q = _db.select(_db.bookFiles).join([
      innerJoin(_db.books, _db.books.id.equalsExp(_db.bookFiles.bookId)),
    ])..where(_db.bookFiles.rootId.equals(rootId));
    return [
      for (final r in await q.get())
        _indexedFile(r.readTable(_db.bookFiles), r.readTable(_db.books)),
    ];
  }

  @override
  Future<IndexedFile?> fileByHash(String partialHash) async {
    final q = _db.select(_db.bookFiles).join([
      innerJoin(_db.books, _db.books.id.equalsExp(_db.bookFiles.bookId)),
    ])..where(_db.books.partialHash.equals(partialHash));
    final r = await q.getSingleOrNull();
    return r == null
        ? null
        : _indexedFile(r.readTable(_db.bookFiles), r.readTable(_db.books));
  }

  @override
  Future<Book> upsertIndexed(IndexedBook b) async {
    final now = _nowMs();
    final deviceId = await _db.deviceId();
    final row = await _db.transaction(() async {
      final existing = await (_db.select(
        _db.books,
      )..where((r) => r.partialHash.equals(b.partialHash))).getSingleOrNull();
      final String id;
      if (existing == null) {
        id = const Uuid().v7();
        await _db
            .into(_db.books)
            .insert(
              BooksCompanion.insert(
                id: id,
                deviceId: deviceId,
                partialHash: b.partialHash,
                format: b.format.name,
                title: Value(b.title),
                author: Value(b.author),
                coverPath: Value(b.coverPath),
                dominantColor: Value(b.dominantColor),
                shelfPath: Value(b.shelfPath),
                addedAt: now,
                hasTextLayer: Value(b.hasTextLayer),
              ),
            );
      } else if (existing.deleted) {
        // Removed by the owner (T727): a rescan finding the file again must not bring it back. Only
        // `BooksRepo.ensureOpened` (the owner opening it) does.
        return existing;
      } else {
        id = existing.id;
        await (_db.update(_db.books)..where((r) => r.id.equals(id))).write(
          BooksCompanion(
            shelfPath: Value(b.shelfPath),
            hasTextLayer: Value(b.hasTextLayer),
            title: existing.title == null && b.title != null
                ? Value(b.title)
                : const Value.absent(),
            author: existing.author == null && b.author != null
                ? Value(b.author)
                : const Value.absent(),
            coverPath: b.coverPath == null
                ? const Value.absent()
                : Value(b.coverPath),
            dominantColor: b.dominantColor == null
                ? const Value.absent()
                : Value(b.dominantColor),
          ),
        );
      }
      await _db
          .into(_db.bookFiles)
          .insertOnConflictUpdate(
            BookFilesCompanion.insert(
              bookId: id,
              localPath: b.localPath,
              presence: 'local',
              sizeBytes: b.sizeBytes,
              rootId: Value(b.rootId),
              mtimeMs: Value(b.mtimeMs),
            ),
          );
      return (_db.select(_db.books)..where((r) => r.id.equals(id))).getSingle();
    });
    if (!row.deleted) await _sink.append('books', row.id, row.toJson());
    return bookFromRow(row);
  }

  @override
  Future<void> markGone(Iterable<String> bookIds) async {
    final ids = bookIds.toList();
    if (ids.isEmpty) return;
    await (_db.update(_db.bookFiles)..where((f) => f.bookId.isIn(ids))).write(
      const BookFilesCompanion(presence: Value('cloud')),
    );
  }

  @override
  Future<void> touchFile({
    required String bookId,
    required String localPath,
    required String? shelfPath,
    required int sizeBytes,
    required int mtimeMs,
    required String rootId,
  }) => _db.transaction(() async {
    await (_db.update(
      _db.bookFiles,
    )..where((f) => f.bookId.equals(bookId))).write(
      BookFilesCompanion(
        localPath: Value(localPath),
        presence: const Value('local'),
        sizeBytes: Value(sizeBytes),
        mtimeMs: Value(mtimeMs),
        rootId: Value(rootId),
      ),
    );
    // `deleted` is left alone: a removed book stays removed when its file is seen again (T727).
    await (_db.update(_db.books)..where((b) => b.id.equals(bookId))).write(
      BooksCompanion(shelfPath: Value(shelfPath)),
    );
    final row = await (_db.select(
      _db.books,
    )..where((b) => b.id.equals(bookId))).getSingle();
    if (!row.deleted) await _sink.append('books', row.id, row.toJson());
  });

  @override
  Stream<List<LibraryEntry>> watchEntries() {
    final query = _db.customSelect(
      'SELECT b.*, f.presence AS f_presence, f.root_id AS f_root, '
      'p.percent AS p_percent, p.updated_at AS p_updated, '
      '(SELECT group_concat(bt.tag_id) FROM book_tags bt '
      ' JOIN tags t ON t.id = bt.tag_id AND t.deleted = 0 '
      ' WHERE bt.book_id = b.id AND bt.deleted = 0) AS tag_ids, '
      '(SELECT group_concat(cb.collection_id) FROM collection_books cb '
      ' JOIN collections c ON c.id = cb.collection_id AND c.deleted = 0 '
      ' WHERE cb.book_id = b.id AND cb.deleted = 0) AS coll_ids '
      'FROM books b LEFT JOIN book_files f ON f.book_id = b.id '
      'LEFT JOIN progress p ON p.book_id = b.id WHERE b.deleted = 0',
      readsFrom: {
        _db.books,
        _db.bookFiles,
        _db.progress,
        _db.bookTags,
        _db.tags,
        _db.collectionBooks,
        _db.collections,
      },
    );
    return query.watch().map((rows) {
      return [
        for (final r in rows)
          LibraryEntry(
            book: bookFromRow(_db.books.map(r.data)),
            presence: _presence(r.read<String?>('f_presence')),
            percent: r.read<double?>('p_percent'),
            lastReadAt: r.read<int?>('p_updated') == null
                ? null
                : _utc(r.read<int>('p_updated')),
            rootId: r.read<String?>('f_root'),
            tagIds: _ids(r.read<String?>('tag_ids')),
            collectionIds: _ids(r.read<String?>('coll_ids')),
          ),
      ];
    });
  }

  @override
  Stream<List<ShelfCount>> watchShelves() {
    final query = _db.customSelect(
      'SELECT f.root_id AS root_id, b.shelf_path AS shelf_path, '
      'r.display_name AS root_name, COUNT(*) AS n FROM books b '
      'JOIN book_files f ON f.book_id = b.id '
      'JOIN watched_roots r ON r.id = f.root_id '
      'WHERE b.deleted = 0 GROUP BY f.root_id, b.shelf_path',
      readsFrom: {_db.books, _db.bookFiles, _db.watchedRoots},
    );
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          ShelfCount(
            ShelfKey(
              rootId: r.read<String>('root_id'),
              shelfPath: r.read<String?>('shelf_path') ?? '',
              rootName: r.read<String>('root_name'),
            ),
            r.read<int>('n'),
          ),
      ],
    );
  }
}

Book bookFromRow(BookRow r) => Book(
  id: r.id,
  partialHash: r.partialHash,
  format: _format(r.format),
  title: r.title,
  author: r.author,
  addedAt: _utc(r.addedAt),
  lastOpenedAt: r.lastOpenedAt == null ? null : _utc(r.lastOpenedAt!),
  shelfPath: r.shelfPath,
  coverPath: r.coverPath,
  dominantColor: r.dominantColor,
  hasTextLayer: r.hasTextLayer,
);

final class DriftCollectionsRepo implements CollectionsRepo {
  DriftCollectionsRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  @override
  Future<Collection> create(String name) async {
    final id = const Uuid().v7();
    await _db
        .into(_db.collections)
        .insert(
          CollectionsCompanion.insert(
            id: id,
            deviceId: await _db.deviceId(),
            name: name,
          ),
        );
    await _sink.append('collections', id, {'id': id, 'name': name});
    return Collection(id: id, name: name);
  }

  @override
  Future<void> rename(String id, String name) async {
    await (_db.update(_db.collections)..where((c) => c.id.equals(id))).write(
      CollectionsCompanion(name: Value(name)),
    );
    await _sink.append('collections', id, {'id': id, 'name': name});
  }

  @override
  Future<void> delete(String id) => _db.transaction(() async {
    await (_db.update(_db.collectionBooks)
          ..where((c) => c.collectionId.equals(id)))
        .write(const CollectionBooksCompanion(deleted: Value(true)));
    await (_db.update(_db.collections)..where((c) => c.id.equals(id))).write(
      const CollectionsCompanion(deleted: Value(true)),
    );
    await _sink.append('collections', id, {'id': id, 'deleted': true});
  });

  @override
  Future<void> add(String collectionId, String bookId) =>
      _db.transaction(() async {
        final existing =
            await (_db.select(_db.collectionBooks)..where(
                  (c) =>
                      c.collectionId.equals(collectionId) &
                      c.bookId.equals(bookId),
                ))
                .getSingleOrNull();
        final String id;
        if (existing == null) {
          id = const Uuid().v7();
          await _db
              .into(_db.collectionBooks)
              .insert(
                CollectionBooksCompanion.insert(
                  id: id,
                  deviceId: await _db.deviceId(),
                  collectionId: collectionId,
                  bookId: bookId,
                ),
              );
        } else {
          id = existing.id;
          await (_db.update(_db.collectionBooks)..where((c) => c.id.equals(id)))
              .write(const CollectionBooksCompanion(deleted: Value(false)));
        }
        await _sink.append('collection_books', id, {
          'id': id,
          'collectionId': collectionId,
          'bookId': bookId,
        });
      });

  @override
  Future<void> remove(String collectionId, String bookId) async {
    await (_db.update(_db.collectionBooks)..where(
          (c) => c.collectionId.equals(collectionId) & c.bookId.equals(bookId),
        ))
        .write(const CollectionBooksCompanion(deleted: Value(true)));
  }

  @override
  Stream<List<Collection>> watchAll() {
    final q = _db.select(_db.collections)
      ..where((c) => c.deleted.equals(false))
      ..orderBy([(c) => OrderingTerm.asc(c.name.lower())]);
    return q.watch().map(
      (rows) => [for (final r in rows) Collection(id: r.id, name: r.name)],
    );
  }
}

final class DriftTagsRepo implements TagsRepo {
  DriftTagsRepo(this._db, this._sink);

  final BkDatabase _db;
  final OpSink _sink;

  @override
  Future<Tag> create(String name) => _db.transaction(() async {
    final trimmed = name.trim();
    final existing = await (_db.select(
      _db.tags,
    )..where((t) => t.name.lower().equals(trimmed.toLowerCase()))).get();
    if (existing.isNotEmpty) {
      final t = existing.first;
      if (t.deleted) {
        await (_db.update(_db.tags)..where((x) => x.id.equals(t.id))).write(
          const TagsCompanion(deleted: Value(false)),
        );
      }
      return Tag(id: t.id, name: t.name);
    }
    final id = const Uuid().v7();
    await _db
        .into(_db.tags)
        .insert(
          TagsCompanion.insert(
            id: id,
            deviceId: await _db.deviceId(),
            name: trimmed,
          ),
        );
    await _sink.append('tags', id, {'id': id, 'name': trimmed});
    return Tag(id: id, name: trimmed);
  });

  @override
  Future<void> delete(String id) => _db.transaction(() async {
    await (_db.update(_db.bookTags)..where((t) => t.tagId.equals(id))).write(
      const BookTagsCompanion(deleted: Value(true)),
    );
    await (_db.update(_db.tags)..where((t) => t.id.equals(id))).write(
      const TagsCompanion(deleted: Value(true)),
    );
    await _sink.append('tags', id, {'id': id, 'deleted': true});
  });

  @override
  Future<void> attach(String tagId, String bookId) => _db.transaction(() async {
    final existing =
        await (_db.select(_db.bookTags)
              ..where((t) => t.tagId.equals(tagId) & t.bookId.equals(bookId)))
            .getSingleOrNull();
    final String id;
    if (existing == null) {
      id = const Uuid().v7();
      await _db
          .into(_db.bookTags)
          .insert(
            BookTagsCompanion.insert(
              id: id,
              deviceId: await _db.deviceId(),
              bookId: bookId,
              tagId: tagId,
            ),
          );
    } else {
      id = existing.id;
      await (_db.update(_db.bookTags)..where((t) => t.id.equals(id))).write(
        const BookTagsCompanion(deleted: Value(false)),
      );
    }
    await _sink.append('book_tags', id, {
      'id': id,
      'bookId': bookId,
      'tagId': tagId,
    });
  });

  @override
  Future<void> detach(String tagId, String bookId) async {
    await (_db.update(_db.bookTags)
          ..where((t) => t.tagId.equals(tagId) & t.bookId.equals(bookId)))
        .write(const BookTagsCompanion(deleted: Value(true)));
  }

  @override
  Stream<List<Tag>> watchAll() {
    final q = _db.select(_db.tags)
      ..where((t) => t.deleted.equals(false))
      ..orderBy([(t) => OrderingTerm.asc(t.name.lower())]);
    return q.watch().map(
      (rows) => [for (final r in rows) Tag(id: r.id, name: r.name)],
    );
  }
}
