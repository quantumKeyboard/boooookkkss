import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // the pending-deletes provider listens to the app lifecycle
  test('removing a finished book keeps its history on Stats', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final book = await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/x',
      sizeBytes: 1,
      title: 'Emma',
    );
    await db.progress.save(
      BookProgress(
        anchor: Anchor(bookId: book.id, chapter: 9, offset: 0),
        percent: 1,
        updatedAt: DateTime.utc(2026, 12, 1),
      ),
    );
    await db.sessions.save(
      ReadingSession(
        id: 's',
        bookId: book.id,
        deviceId: 'd',
        startedAt: DateTime.utc(2026, 12, 1, 20),
        endedAt: DateTime.utc(2026, 12, 1, 21),
        activeSeconds: 3600,
        charsRead: 9000,
      ),
    );
    final c = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
    );
    addTearDown(c.dispose);
    // Keep the streams alive and let the first values arrive.
    for (final p in [
      progressPercentsProvider,
      allBookTitlesProvider,
      sessionsProvider,
      libraryEntriesProvider,
    ]) {
      c.listen(p, (_, _) {});
    }
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 400));
    await settle();
    expect(c.read(statsSummaryProvider).booksFinished, 1);

    await db.books.remove(book.id);
    await settle();
    expect(c.read(libraryEntriesProvider).value, isEmpty);
    expect(c.read(statsSummaryProvider).booksFinished, 1);
    expect(c.read(allBookTitlesProvider).value, {book.id: 'Emma'});
    expect(c.read(sessionsProvider).value, hasLength(1));
  });
}
