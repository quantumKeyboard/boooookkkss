// T621: a flat export left by Phase 5 (`<folder>/<title>.md` with a `book_id` of a library book) is moved into `Books/`
// when the folder is used by the new layout, on Windows and on the emulator. A file that is not ours stays.
// Run: `flutter test integration_test/notes_migration_test.dart -d windows` (or `-d emulator-5554`).
import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/books.dart';
import 'support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a flat Phase 5 export moves into Books/', (tester) async {
    relaxRootFfiBudget();
    final support = Directory.systemTemp.createTempSync('bk_mig_');
    final notes = Directory('${support.path}/notes')..createSync();
    final bookPath = testBook(support, epub: true);
    await tester.pumpWidget(
      BoooookkkssApp(
        overrides: [
          appSupportDirProvider.overrideWith((ref) async => support.path),
          pickBookFileProvider.overrideWithValue(() async => bookPath),
          notesMigrationDelayProvider.overrideWithValue(Duration.zero),
          exportFolderProvider.overrideWith((ref) async {
            final db = await ref.watch(appDatabaseProvider.future);
            return DesktopExportFolder(
              settings: db.settings,
              pickDirectory: () async => notes.path,
            );
          }),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(HomeScreen.openBookButtonKey));
    await pumpUntil(
      tester,
      () => find.byType(PageTiles).evaluate().isNotEmpty,
      what: 'the first page',
    );
    await settle(tester);
    final r = OpenReader(tester);
    final container = r.container;
    final db = await container.read(appDatabaseProvider.future);
    final book = (await db.books.byId(r.bookId))!;
    await db.annotations.add(
      bookId: r.bookId,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: Anchor(bookId: r.bookId, chapter: 1, offset: 0),
        end: Anchor(bookId: r.bookId, chapter: 1, offset: 9),
        quote: 'persuaded',
      ),
    );
    await closeReader(tester, r);

    // What Phase 5 left behind, and a note of the owner's own.
    final flat = File('${notes.path}/${book.title}.md')
      ..writeAsStringSync(
        '---\ntitle: "x"\nbook_id: "${r.bookId}"\n---\n\n# old\n',
      );
    final own = File('${notes.path}/my own note.md')
      ..writeAsStringSync('# mine\n');

    // Using the folder (the new layout) moves it.
    final settings = await container.read(notesSettingsProvider.future);
    await settings.setFolder(notes.path);
    final moved = File('${notes.path}/Books/${book.title}.md');
    await pumpUntil(
      tester,
      () => moved.existsSync() && !flat.existsSync(),
      what: 'the flat file to move into Books/',
    );
    expect(moved.readAsStringSync(), contains('persuaded'));
    expect(moved.readAsStringSync(), isNot(contains('# old')));
    expect(own.readAsStringSync(), '# mine\n'); // not ours: untouched
    expect(await settings.layoutVersion(), 2);
  });
}
