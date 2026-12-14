// The Library end to end on a real device: a generated library (30 books in nested folders) is added as a
// folder, scanned and covered; its shelves are listed; a cover opens the detail screen, Continue reaches the
// reader; the pull-out lifts a cover (mouse hover on Windows, a long press on Android); a book moved between
// folders keeps its identity and its progress.
//
//   cd app && flutter test integration_test/library_test.dart -d windows
//   cd app && flutter test integration_test/library_test.dart -d emulator-5554
import 'dart:io';

import 'package:boooookkkss/features/detail/book_detail_screen.dart';
import 'package:boooookkkss/features/library/folder_source.dart';
import 'package:boooookkkss/features/library/library_cover.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/library/organise.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/reader/reader_screen.dart';
import 'package:boooookkkss/main.dart';
import 'package:design_system/design_system.dart' show CoverCard;
import 'package:domain/domain.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart'
    show pumpUntil, relaxRootFfiBudget, report, settle;
import 'support/library_gen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets(
    'Library: add a folder, shelves and covers, detail, reader, pull-out, a move',
    (tester) async {
      final scratch = Directory.systemTemp.createTempSync('bk_lib_');
      final support = Directory('${scratch.path}/support')..createSync();
      final books = Directory('${scratch.path}/Books')..createSync();
      const count = 30;
      expect(generateLibrary(books, epubs: 20, pdfs: 10), count);
      final total = Stopwatch()..start();

      await tester.pumpWidget(
        BoooookkkssApp(
          initialLocation: '/library',
          overrides: [
            appSupportDirProvider.overrideWith((ref) async => support.path),
            folderSourceProvider.overrideWith((ref) async {
              final db = await ref.watch(appDatabaseProvider.future);
              return DesktopFolderSource(
                library: db.library,
                pickDirectory: () async => books.path,
              );
            }),
          ],
        ),
      );
      await pumpUntil(
        tester,
        () => find.byType(LibraryScreen).evaluate().isNotEmpty,
        what: 'the Library',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LibraryScreen)),
      );
      // Keep the streams alive for the reads below.
      container.listen(libraryEntriesProvider, (_, _) {});
      container.listen(shelvesProvider, (_, _) {});
      await pumpUntil(
        tester,
        () => find.byKey(LibraryScreen.addBooksKey).evaluate().isNotEmpty,
        what: 'the empty state',
      );
      final firstPaint = total.elapsedMilliseconds;

      // Add folder (the picker answers with the generated library) → scan → every book has a cover.
      final scan = Stopwatch()..start();
      await tester.tap(find.byKey(LibraryScreen.addBooksKey));
      List<LibraryEntry> entries() =>
          container.read(libraryEntriesProvider).value ?? const [];
      await pumpUntil(
        tester,
        () =>
            entries().length == count &&
            entries().every((e) => e.book.coverPath != null),
        what: '$count books with covers',
        timeout: const Duration(minutes: 3),
      );
      final scanMs = scan.elapsedMilliseconds;
      await pumpUntil(
        tester,
        () => find.byType(CoverCard).evaluate().isNotEmpty,
        what: 'a cover in the grid',
      );
      final firstCover = scan.elapsedMilliseconds;
      report(
        'TIMING library first paint (empty state) $firstPaint ms; '
        'scan of $count books $scanMs ms; first cover on screen $firstCover ms',
      );

      // Shelves: one per folder, titles unique, counts add up; covers are files.
      final shelves = container.read(shelvesProvider);
      expect(shelves.length, 30);
      expect(shelves.map((s) => s.title).toSet().length, 30);
      expect(shelves.fold<int>(0, (n, s) => n + s.count), count);
      for (final e in entries()) {
        expect(
          File('${support.path}/covers/${e.book.coverPath}').existsSync(),
          isTrue,
        );
        expect(e.book.shelfPath, isNotNull);
      }

      // A cover opens the detail; Continue opens the reader.
      final first = tester.widget<LibraryCover>(
        find.byType(LibraryCover).first,
      );
      await tester.tap(find.byType(LibraryCover).first);
      await pumpUntil(
        tester,
        () => find.byType(BookDetailScreen).evaluate().isNotEmpty,
        what: 'the detail',
      );
      await settle(tester, frames: 15);
      expect(
        find.text((first.entry.book.title ?? '').toUpperCase()),
        findsWidgets,
      );
      await tester.tap(find.byKey(BookDetailScreen.continueKey));
      await pumpUntil(
        tester,
        () => find.byType(ReaderScreen).evaluate().isNotEmpty,
        what: 'the reader',
      );
      await settle(tester, frames: 40);
      GoRouter.of(tester.element(find.byType(ReaderScreen))).pop();
      await settle(tester, frames: 15);
      GoRouter.of(tester.element(find.byType(BookDetailScreen))).pop();
      await settle(tester, frames: 15);
      expect(find.byType(LibraryScreen), findsOneWidget);

      // Pull-out: hover (Windows) or press and hold (Android) lifts a cover; leaving / releasing lowers it.
      bool lifted() => tester
          .widget<CoverCard>(
            find.descendant(
              of: find.byType(LibraryCover).first,
              matching: find.byType(CoverCard),
            ),
          )
          .lifted;
      final centre = tester.getCenter(find.byType(LibraryCover).first);
      if (Platform.isAndroid) {
        final touch = await tester.startGesture(centre);
        await tester.pump(const Duration(milliseconds: 1000));
        expect(lifted(), isFalse);
        await tester.pump(const Duration(milliseconds: 500));
        expect(lifted(), isTrue);
        await touch.up();
        await settle(tester, frames: 10);
        // Letting go of a pulled cover is the long press: the menu for the book.
        expect(find.byKey(OrganiseKeys.newCollection), findsOneWidget);
        await tester.tapAt(Offset(tester.view.physicalSize.width / 2, 200));
        await settle(tester, frames: 15);
      } else {
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(centre);
        await tester.pump(const Duration(milliseconds: 1000));
        expect(lifted(), isFalse);
        await tester.pump(const Duration(milliseconds: 500));
        expect(lifted(), isTrue);
        await mouse.moveTo(Offset.zero);
        await tester.pump(const Duration(milliseconds: 300));
        expect(lifted(), isFalse);
        await mouse.removePointer();
      }

      // A move between folders keeps the book's identity and its progress.
      final db = await container.read(appDatabaseProvider.future);
      final moved = entries().firstWhere(
        (e) => e.book.format == BookFormat.epub,
      );
      final id = moved.book.id;
      await db.progress.save(
        BookProgress(
          anchor: Anchor(bookId: id, chapter: 0, offset: 5),
          percent: 0.5,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
      final file = await db.library.fileByHash(moved.book.partialHash);
      final from = File(file!.localPath);
      final to = Directory('${books.path}/Moved here')..createSync();
      from.renameSync('${to.path}/${from.uri.pathSegments.last}');
      final rescan = Stopwatch()..start();
      await tester.runAsync(
        () => container.read(libraryActionsProvider).rescanAll(),
      );
      await pumpUntil(tester, () {
        final now = entries().where((e) => e.book.id == id);
        return now.isNotEmpty && now.first.book.shelfPath == 'Moved here';
      }, what: 'the moved book on its new shelf');
      report('TIMING rescan after a move ${rescan.elapsedMilliseconds} ms');
      final after = entries().singleWhere((e) => e.book.id == id);
      expect(entries().length, count, reason: 'no duplicate, nothing lost');
      expect(after.book.partialHash, moved.book.partialHash);
      expect(after.percent, closeTo(0.5, 1e-9));
      expect(after.presence, BookPresence.local);
      expect(
        container.read(shelvesProvider).any((s) => s.title == 'Moved here'),
        isTrue,
      );

      // Best effort: the database and the folder watcher may still hold files for a moment.
      try {
        scratch.deleteSync(recursive: true);
      } on FileSystemException {
        // left in the temp directory
      }
    },
  );
}
