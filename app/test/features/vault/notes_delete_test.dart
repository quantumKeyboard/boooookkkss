import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart'
    show appDatabaseProvider;
import 'package:boooookkkss/features/vault/vault_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a pending delete leaves the Vault notes list at once and Undo '
      'puts it back', (tester) async {
    final db = AppDatabase.inMemory();
    late String id;
    await tester.runAsync(() async {
      final book = await db.books.ensureOpened(
        partialHash: 'h',
        format: BookFormat.epub,
        localPath: '/x',
        sizeBytes: 1,
        title: 'Emma',
      );
      final a = await db.annotations.add(
        bookId: book.id,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: book.id, chapter: 0, offset: 1),
          end: Anchor(bookId: book.id, chapter: 0, offset: 4),
          quote: 'abc',
        ),
      );
      id = a.id;
    });
    final c = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWith((ref) async => db)],
    );
    addTearDown(() async {
      c.dispose();
      await tester.runAsync(db.close);
    });
    c.listen(allAnnotationsProvider, (_, _) {});
    Future<int> count() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump(const Duration(milliseconds: 10));
      return c.read(allAnnotationsProvider).value?.length ?? -1;
    }

    expect(await count(), 1);
    c.read(pendingDeletesProvider.notifier).schedule(id, () async {});
    expect(await count(), 0, reason: 'hidden at once');
    c.read(pendingDeletesProvider.notifier).undo(id);
    expect(await count(), 1, reason: 'Undo: back, nothing was written');
  });
}
