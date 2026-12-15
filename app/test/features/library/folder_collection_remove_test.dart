import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/library/organise.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _root = WatchedRoot(
  id: 'r1',
  kind: RootKind.folder,
  path: '/lib',
  displayName: 'Books',
  addedAt: DateTime.utc(2026),
);

final class _Actions extends LibraryActions {
  _Actions(super.ref, this.log, this.count);

  final List<String> log;
  final int count;

  @override
  Future<int> booksIn(WatchedRoot root) async => count;

  @override
  Future<void> removeRoot(WatchedRoot root, {bool alsoBooks = false}) async =>
      log.add('remove ${root.id} alsoBooks=$alsoBooks');
}

void main() {
  setUpAll(loadDesignSystemFonts);

  late AppDatabase db;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpHost(
    WidgetTester tester, {
    int booksInFolder = 3,
    List<String>? log,
  }) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    db = AppDatabase.inMemory();
    await tester.runAsync(() async {
      await db.collections.create('Favourites');
      await db.tags.create('classic');
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await db.close();
      });
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          watchedRootsProvider.overrideWith((ref) => Stream.value([_root])),
          if (log != null)
            libraryActionsProvider.overrideWith(
              (ref) => _Actions(ref, log, booksInFolder),
            ),
        ],
        child: MaterialApp(
          theme: BkTheme.dark(),
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(
                children: [
                  TextButton(
                    key: const Key('open.collections'),
                    onPressed: () => showCollectionsSheet(context),
                    child: const Text('c'),
                  ),
                  TextButton(
                    key: const Key('open.folders'),
                    onPressed: () => showFoldersSheet(context, ref),
                    child: const Text('f'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<int> count(
    WidgetTester tester,
    Stream<List<Object>> Function() s,
  ) async => (await tester.runAsync(() => s().first))!.length;

  Future<String> collectionId(WidgetTester tester) async =>
      (await tester.runAsync(() => db.collections.watchAll().first))!.single.id;
  Future<String> tagId(WidgetTester tester) async =>
      (await tester.runAsync(() => db.tags.watchAll().first))!.single.id;

  testWidgets('deleting a collection: hidden, Undo restores, else written', (
    tester,
  ) async {
    await pumpHost(tester);
    final id = await collectionId(tester);
    await tester.tap(find.byKey(const Key('open.collections')));
    await settle(tester);
    expect(find.text('Favourites'), findsOneWidget);

    await tester.tap(find.byKey(OrganiseKeys.manageDelete(id)));
    await settle(tester);
    expect(find.text('Favourites'), findsNothing);
    expect(find.text('Collection "Favourites" deleted'), findsOneWidget);
    expect(await count(tester, db.collections.watchAll), 1, reason: 'not yet');

    await tester.tap(find.byKey(const Key('undo.banner.undo')));
    await settle(tester);
    expect(find.text('Favourites'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(await count(tester, db.collections.watchAll), 1);

    await tester.tap(find.byKey(OrganiseKeys.manageDelete(id)));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(await count(tester, db.collections.watchAll), 0);
  });

  testWidgets('tags are listed in the same sheet and deleted with Undo', (
    tester,
  ) async {
    await pumpHost(tester);
    final id = await tagId(tester);
    await tester.tap(find.byKey(const Key('open.collections')));
    await settle(tester);
    expect(find.text('classic'), findsOneWidget);

    await tester.tap(find.byKey(OrganiseKeys.manageDeleteTag(id)));
    await settle(tester);
    expect(find.text('classic'), findsNothing);
    expect(find.text('Tag "classic" deleted'), findsOneWidget);
    await tester.tap(find.byKey(const Key('undo.banner.undo')));
    await settle(tester);
    expect(find.text('classic'), findsOneWidget);

    await tester.tap(find.byKey(OrganiseKeys.manageDeleteTag(id)));
    await settle(tester);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(await count(tester, db.tags.watchAll), 0);
  });

  testWidgets('a folder asks first; Cancel removes nothing', (tester) async {
    final log = <String>[];
    await pumpHost(tester, log: log);
    await tester.tap(find.byKey(const Key('open.folders')));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);
    expect(find.text('Stop watching "Books"?'), findsOneWidget);
    expect(find.text('Also remove its 3 books from the library'), findsOne);
    await tester.tap(find.byKey(const Key('confirm.cancel')));
    await settle(tester);
    expect(log, isEmpty);
  });

  testWidgets('confirming keeps its books; the option removes them too', (
    tester,
  ) async {
    final log = <String>[];
    await pumpHost(tester, log: log);
    await tester.tap(find.byKey(const Key('open.folders')));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await settle(tester);
    expect(log, ['remove r1 alsoBooks=false']);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm.option')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await settle(tester);
    expect(log.last, 'remove r1 alsoBooks=true');
  });

  testWidgets('an empty folder has no "also remove" option', (tester) async {
    await pumpHost(tester, booksInFolder: 0, log: []);
    await tester.tap(find.byKey(const Key('open.folders')));
    await settle(tester);
    await tester.tap(find.byIcon(Icons.delete_outline));
    await settle(tester);
    expect(find.byKey(const Key('confirm.option')), findsNothing);
  });
}
