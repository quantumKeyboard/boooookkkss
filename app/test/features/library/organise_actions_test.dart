import 'package:boooookkkss/features/library/organise.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('DbOrganiseActions writes through to the repos', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final c = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
    );
    addTearDown(c.dispose);
    final actions = c.read(organiseActionsProvider);
    final root = await db.library.addRoot(
      kind: RootKind.folder,
      path: '/b',
      displayName: 'b',
    );
    final book = await db.library.upsertIndexed(
      IndexedBook(
        partialHash: 'h1',
        format: BookFormat.epub,
        localPath: '/b/one.epub',
        sizeBytes: 10,
        mtimeMs: 1,
        rootId: root.id,
        shelfPath: '',
        title: 'One',
      ),
    );

    final coll = await actions.createCollection('Reads');
    await actions.addToCollection(coll.id, book.id);
    final tag = await actions.createTag('x');
    await actions.attachTag(tag.id, book.id);
    var entry = (await db.library.watchEntries().first).single;
    expect(entry.collectionIds, {coll.id});
    expect(entry.tagIds, {tag.id});

    await actions.renameCollection(coll.id, 'Read');
    expect((await db.collections.watchAll().first).single.name, 'Read');
    await actions.removeFromCollection(coll.id, book.id);
    await actions.detachTag(tag.id, book.id);
    entry = (await db.library.watchEntries().first).single;
    expect(entry.collectionIds, isEmpty);
    expect(entry.tagIds, isEmpty);

    await actions.deleteCollection(coll.id);
    expect(await db.collections.watchAll().first, isEmpty);
  });
}
