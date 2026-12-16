// Deleting and undoing on a real device (T731), with the real database and indexer: a book is removed from the
// library, brought back with Undo, removed again and stays removed after a rescan while its file is untouched; a
// highlight and a reading session are deleted through the undo window and are gone from the database.
//
//   cd app && flutter test integration_test/delete_test.dart -d windows
//   cd app && flutter test integration_test/delete_test.dart -d emulator-5554
import 'dart:io';

import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:boooookkkss/features/library/folder_source.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/library_screen.dart';
import 'package:boooookkkss/features/library/organise.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/main.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'support/harness.dart'
    show pumpUntil, relaxRootFfiBudget, report, settle;
import 'support/library_gen.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  relaxRootFfiBudget();

  testWidgets(
    'remove a book and undo, remove and rescan, delete a highlight and a session',
    (tester) async {
      final scratch = Directory.systemTemp.createTempSync('bk_del_');
      final support = Directory('${scratch.path}/support')..createSync();
      final books = Directory('${scratch.path}/Books')..createSync();
      const count = 3;
      expect(generateLibrary(books, epubs: count, pdfs: 0), count);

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
      container.listen(libraryEntriesProvider, (_, _) {});
      List<LibraryEntry> entries() =>
          container.read(libraryEntriesProvider).value ?? const [];
      await pumpUntil(
        tester,
        () => find.byKey(LibraryScreen.addBooksKey).evaluate().isNotEmpty,
        what: 'the empty state',
      );
      await tester.tap(find.byKey(LibraryScreen.addBooksKey));
      await pumpUntil(
        tester,
        () => entries().length == count,
        what: '$count books',
        timeout: const Duration(minutes: 2),
      );
      final db = await container.read(appDatabaseProvider.future);
      final target = entries().first.book;
      final file = File((await db.books.localPath(target.id))!);
      expect(file.existsSync(), isTrue);

      Future<void> removeViaSheet() async {
        final context = tester.element(find.byType(LibraryScreen));
        // ignore: unawaited_futures
        showOrganiseSheet(context, target.id);
        await pumpUntil(
          tester,
          () => find.byKey(OrganiseKeys.remove).evaluate().isNotEmpty,
          what: 'the organise sheet',
        );
        await settle(tester, frames: 20); // the sheet slides in
        await tester.ensureVisible(find.byKey(OrganiseKeys.remove));
        await settle(tester, frames: 10);
        await tester.tap(find.byKey(OrganiseKeys.remove));
        await pumpUntil(
          tester,
          () => find.byKey(const Key('confirm.ok')).evaluate().isNotEmpty,
          what: 'the confirm sheet',
        );
        await settle(tester, frames: 20); // the confirm sheet slides in
        await tester.ensureVisible(find.byKey(const Key('confirm.ok')));
        await settle(tester, frames: 5);
        await tester.tap(find.byKey(const Key('confirm.ok')));
        await settle(tester, frames: 10);
      }

      // Remove → hidden at once; Undo → back, nothing written.
      await removeViaSheet();
      expect(entries().any((e) => e.book.id == target.id), isFalse);
      expect(find.text('"${target.title}" removed'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await settle(tester, frames: 10);
      expect(entries().any((e) => e.book.id == target.id), isTrue);
      await tester.pump(const Duration(seconds: 6));
      expect((await db.library.watchEntries().first).length, count);

      // Remove for real: written after the undo window; a rescan does not bring it back; the file stays.
      await removeViaSheet();
      await pumpUntil(
        tester,
        () => false || entries().length == count - 1,
        what: 'the book hidden',
      );
      final stop = DateTime.now().add(const Duration(seconds: 20));
      while ((await db.library.watchEntries().first).length == count) {
        if (DateTime.now().isAfter(stop)) fail('the removal was never written');
        await tester.pump(const Duration(milliseconds: 100));
      }
      await container.read(libraryActionsProvider).rescanAll();
      await settle(tester, frames: 30);
      expect(
        (await db.library.watchEntries().first).any(
          (e) => e.book.id == target.id,
        ),
        isFalse,
        reason: 'a rescan must not revive a removed book',
      );
      expect(
        file.existsSync(),
        isTrue,
        reason: "the owner's file is never deleted",
      );

      // A highlight and a session go through the same undo window.
      final other = entries().first.book;
      final a = await db.annotations.add(
        bookId: other.id,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: other.id, chapter: 0, offset: 1),
          end: Anchor(bookId: other.id, chapter: 0, offset: 9),
        ),
      );
      final s = ReadingSession(
        id: 'session-1',
        bookId: other.id,
        deviceId: await db.deviceId(),
        startedAt: DateTime.utc(2026, 12, 1, 20),
        endedAt: DateTime.utc(2026, 12, 1, 21),
        activeSeconds: 3600,
        charsRead: 9000,
      );
      await db.sessions.save(s);
      final pending = container.read(pendingDeletesProvider.notifier);
      pending.schedule(a.id, () => db.annotations.delete(a.id));
      pending.schedule(s.id, () => db.sessions.save(s.copyWith(deleted: true)));
      expect(await db.annotations.watchBook(other.id).first, hasLength(1));
      final end = DateTime.now().add(const Duration(seconds: 20));
      while ((await db.annotations.watchBook(other.id).first).isNotEmpty ||
          (await db.sessions.watchBook(other.id).first).isNotEmpty) {
        if (DateTime.now().isAfter(end)) fail('the deletes were never written');
        await tester.pump(const Duration(milliseconds: 100));
      }
      report(
        'delete_test: remove, undo, rescan, highlight and session deletes OK',
      );
    },
  );
}
