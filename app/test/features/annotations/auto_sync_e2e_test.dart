import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('with auto-sync on, a highlight and then its deletion reach the file '
      'within 5 s', () async {
    final db = AppDatabase.inMemory();
    final dir = await Directory.systemTemp.createTemp('bk_autosync');
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    final book = await db.books.ensureOpened(
      partialHash: 'p',
      format: BookFormat.epub,
      localPath: 'C:/p.epub',
      sizeBytes: 1,
      title: 'Persuasion',
    );
    await db.settings.put(SettingsKeys.annotationsExportFolder, dir.path);
    await db.settings.put(SettingsKeys.annotationsAutoSync, 'true');
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => db),
        exportFolderProvider.overrideWith(
          (ref) async => DesktopExportFolder(settings: db.settings),
        ),
        annotationExporterProvider.overrideWith(
          (ref) async => AnnotationExporter(
            db: db,
            outline: (_) async =>
                (outline: const <OutlineItem>[], fixedLayout: false),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(annotationAutoSyncProvider, (_, _) {});
    // Running once the setting is read.
    for (var i = 0; i < 50; i++) {
      if (container.read(autoSyncEnabledProvider).value == true) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await container.read(annotationAutoSyncProvider.future);

    final file = File('${dir.path}/Persuasion.md');
    Future<Duration> until(bool Function(String text) ok) async {
      final watch = Stopwatch()..start();
      while (watch.elapsed < const Duration(seconds: 5)) {
        if (file.existsSync() && ok(file.readAsStringSync())) {
          return watch.elapsed;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      fail('file not updated within 5 s');
    }

    final a = await db.annotations.add(
      bookId: book.id,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: Anchor(bookId: book.id, chapter: 0, offset: 0),
        end: Anchor(bookId: book.id, chapter: 0, offset: 9),
        quote: 'persuaded',
      ),
    );
    final added = await until((t) => t.contains('> persuaded'));
    await db.annotations.delete(a.id);
    final deleted = await until((t) => !t.contains('> persuaded'));
    // ignore: avoid_print
    print(
      'auto-sync: add → file ${added.inMilliseconds} ms, '
      'delete → file ${deleted.inMilliseconds} ms',
    );
    expect(added, lessThan(const Duration(seconds: 5)));
    expect(added, greaterThanOrEqualTo(const Duration(milliseconds: 900)));
  });

  test('on start with auto-sync on, a book changed while it was off is '
      'rewritten (catch-up, T523)', () async {
    final db = AppDatabase.inMemory();
    final dir = await Directory.systemTemp.createTemp('bk_catchup');
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    final book = await db.books.ensureOpened(
      partialHash: 'e',
      format: BookFormat.epub,
      localPath: 'C:/e.epub',
      sizeBytes: 1,
      title: 'Emma',
    );
    // Highlighted while auto-sync was off: no file yet.
    await db.annotations.add(
      bookId: book.id,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: Anchor(bookId: book.id, chapter: 0, offset: 0),
        end: Anchor(bookId: book.id, chapter: 0, offset: 5),
        quote: 'while',
      ),
    );
    await db.settings.put(SettingsKeys.annotationsExportFolder, dir.path);
    await db.settings.put(SettingsKeys.annotationsAutoSync, 'true');
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWith((ref) async => db),
        exportFolderProvider.overrideWith(
          (ref) async => DesktopExportFolder(settings: db.settings),
        ),
        annotationExporterProvider.overrideWith(
          (ref) async => AnnotationExporter(
            db: db,
            outline: (_) async =>
                (outline: const <OutlineItem>[], fixedLayout: false),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(annotationAutoSyncProvider, (_, _) {});
    final file = File('${dir.path}/Emma.md');
    final watch = Stopwatch()..start();
    while (!file.existsSync() && watch.elapsed < const Duration(seconds: 10)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(file.existsSync(), isTrue);
    expect(file.readAsStringSync(), contains('> while'));
    expect(watch.elapsed, greaterThanOrEqualTo(autoSyncCatchUpDelay));
  });
}
