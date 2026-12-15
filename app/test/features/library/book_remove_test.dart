import 'dart:io';

import 'package:boooookkkss/features/library/book_remove.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/organise.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(loadDesignSystemFonts);

  late AppDatabase db;
  late Directory tmp;
  late String emma, persuasion;
  final deleted = <String>[];

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Emma is a picked copy inside the app's books dir; Persuasion is the owner's own file in a watched folder.
  Future<void> setup(WidgetTester tester, {double width = 400}) async {
    tester.view
      ..physicalSize = Size(width, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    deleted.clear();
    db = AppDatabase.inMemory();
    tmp = Directory.systemTemp.createTempSync('bk_remove');
    final booksDir = '${tmp.path}/books';
    final copy = File('$booksDir/h1.epub');
    final own = File('${tmp.path}/Library/Persuasion.epub');
    await tester.runAsync(() async {
      copy
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
      own
        ..createSync(recursive: true)
        ..writeAsStringSync('y');
      emma = (await db.books.ensureOpened(
        partialHash: 'h1',
        format: BookFormat.epub,
        localPath: copy.path,
        sizeBytes: 1,
        title: 'Emma',
      )).id;
      persuasion = (await db.books.ensureOpened(
        partialHash: 'h2',
        format: BookFormat.epub,
        localPath: own.path,
        sizeBytes: 1,
        title: 'Persuasion',
      )).id;
      await db.annotations.add(
        bookId: emma,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: emma, chapter: 0, offset: 1),
          end: Anchor(bookId: emma, chapter: 0, offset: 5),
        ),
      );
    });
    addTearDown(() async {
      // Unmount first: live drift streams must not outlive the database.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await db.close();
      });
      tmp.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          appBooksDirProvider.overrideWith((ref) async => booksDir),
          appCopyDeleterProvider.overrideWithValue((path) async {
            deleted.add(path);
            File(path).deleteSync();
          }),
        ],
        child: MaterialApp(
          theme: BkTheme.dark(),
          home: Consumer(
            builder: (context, ref, _) {
              final titles = [
                for (final e
                    in ref.watch(libraryEntriesProvider).value ??
                        const <LibraryEntry>[])
                  e.book.title,
              ];
              final recent = [
                for (final b
                    in ref.watch(recentBooksProvider).value ?? const <Book>[])
                  b.title,
              ];
              return Scaffold(
                body: Column(
                  children: [
                    Text('library:${titles.join(',')}', key: const Key('lib')),
                    Text('recent:${recent.join(',')}', key: const Key('rec')),
                    TextButton(
                      key: const Key('menu.emma'),
                      onPressed: () => showOrganiseSheet(context, emma),
                      child: const Text('menu'),
                    ),
                    TextButton(
                      key: const Key('menu.persuasion'),
                      onPressed: () => showOrganiseSheet(context, persuasion),
                      child: const Text('menu2'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    await settle(tester);
  }

  Future<void> removeVia(
    WidgetTester tester,
    String menuKey, {
    bool alsoNotes = false,
  }) async {
    await tester.tap(find.byKey(Key(menuKey)));
    await settle(tester);
    await tester.ensureVisible(find.byKey(OrganiseKeys.remove));
    await tester.tap(find.byKey(OrganiseKeys.remove));
    await settle(tester);
    if (alsoNotes) {
      await tester.tap(find.byKey(const Key('confirm.option')));
      await settle(tester);
    }
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await settle(tester);
  }

  Text text(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key)));

  Future<bool> stillInLibrary(WidgetTester tester, String id) async =>
      (await tester.runAsync(() => db.library.watchEntries().first))!
          .any((e) => e.book.id == id);

  testWidgets('the sheet asks first, mentions the private copy; Cancel keeps', (
    tester,
  ) async {
    await setup(tester);
    await tester.tap(find.byKey(const Key('menu.emma')));
    await settle(tester);
    await tester.ensureVisible(find.byKey(OrganiseKeys.remove));
    await tester.tap(find.byKey(OrganiseKeys.remove));
    await settle(tester);
    expect(find.text('Remove "Emma" from your library?'), findsOneWidget);
    expect(find.textContaining("app's private copy"), findsOneWidget);
    expect(
      find.text('Also delete its highlights, notes and reading history'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('confirm.cancel')));
    await settle(tester);
    expect(text(tester, 'lib').data, 'library:Emma,Persuasion');
    expect(await stillInLibrary(tester, emma), isTrue);
  });

  testWidgets('Remove hides the book at once, writes after the window', (
    tester,
  ) async {
    await setup(tester);
    await removeVia(tester, 'menu.emma');
    expect(text(tester, 'lib').data, 'library:Persuasion');
    expect(text(tester, 'rec').data, 'recent:Persuasion');
    expect(find.text('"Emma" removed'), findsOneWidget);
    expect(await stillInLibrary(tester, emma), isTrue, reason: 'not yet');
    expect(deleted, isEmpty);

    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(await stillInLibrary(tester, emma), isFalse);
    // Notes are kept by default.
    expect(
      await tester.runAsync(() => db.annotations.watchBook(emma).first),
      hasLength(1),
    );
  });

  testWidgets('Undo brings the book back and writes nothing', (tester) async {
    await setup(tester);
    await removeVia(tester, 'menu.emma');
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(text(tester, 'lib').data, 'library:Emma,Persuasion');
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);
    expect(await stillInLibrary(tester, emma), isTrue);
    expect(deleted, isEmpty);
  });

  testWidgets(
    'the app copy of a picked book is deleted; the owner file stays',
    (tester) async {
      await setup(tester);
      await removeVia(tester, 'menu.emma');
      await removeVia(tester, 'menu.persuasion');
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(deleted, ['${tmp.path}/books/h1.epub']);
      expect(File('${tmp.path}/books/h1.epub').existsSync(), isFalse);
      expect(File('${tmp.path}/Library/Persuasion.epub').existsSync(), isTrue);
    },
  );

  testWidgets('"also delete" tombstones its highlights, notes and sessions', (
    tester,
  ) async {
    await setup(tester);
    await removeVia(tester, 'menu.emma', alsoNotes: true);
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(
      await tester.runAsync(() => db.annotations.watchBook(emma).first),
      isEmpty,
    );
  });

  testWidgets('removing the last book leaves an empty library; wide window', (
    tester,
  ) async {
    await setup(tester, width: 1000);
    await removeVia(tester, 'menu.emma');
    await removeVia(tester, 'menu.persuasion');
    expect(text(tester, 'lib').data, 'library:');
    expect(text(tester, 'rec').data, 'recent:');
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    expect(
      await tester.runAsync(() => db.library.watchEntries().first),
      isEmpty,
    );
  });

  test('isAppCopy only matches paths inside the books dir', () {
    expect(isAppCopy('/a/books/h.epub', '/a/books'), isTrue);
    expect(isAppCopy(r'C:\a\books\h.epub', r'C:\a\books'), isTrue);
    expect(isAppCopy('/a/booksX/h.epub', '/a/books'), isFalse);
    expect(isAppCopy('/b/Persuasion.epub', '/a/books'), isFalse);
  });
}
