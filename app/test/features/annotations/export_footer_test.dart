import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

void main() {
  testWidgets('Export… asks for a folder once and writes the book file there', (
    tester,
  ) async {
    final dir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('bk_export_ui'),
    ))!;
    addTearDown(() => tester.runAsync(() => dir.delete(recursive: true)));
    final h = ReaderHarness(
      FakeBookDocument(contentTop: 10, contentBottom: 510),
    );
    var asked = 0;
    await h.pump(
      tester,
      size: const Size(400, 800),
      overrides: [
        exportFolderProvider.overrideWith(
          (ref) async => DesktopExportFolder(
            settings: h.db.settings,
            pickDirectory: () async {
              asked++;
              return dir.path;
            },
          ),
        ),
        annotationExporterProvider.overrideWith(
          (ref) async => AnnotationExporter(
            db: h.db,
            outline: (_) async =>
                (outline: const <OutlineItem>[], fixedLayout: false),
          ),
        ),
      ],
    );
    await tester.runAsync(
      () => h.db.annotations.add(
        bookId: h.bookId,
        kind: AnnotationKind.highlight,
        range: TextRange(
          start: Anchor(bookId: h.bookId, chapter: 0, offset: 1),
          end: Anchor(bookId: h.bookId, chapter: 0, offset: 4),
          quote: 'exported words',
        ),
      ),
    );
    await tester.tapAt(const Offset(200, 150));
    await h.settle(tester, rounds: 3);
    await tester.tap(find.byKey(const Key('sheet.annotations')));
    await h.settle(tester, rounds: 6);
    expect(find.text('No folder yet'), findsOneWidget);

    Future<void> exportNow() async {
      await tester.tap(find.byKey(const Key('export.run')));
      await h.settle(tester, rounds: 20);
    }

    await exportNow();
    final name = '${FakeBookDocument().title}.md';
    expect(find.text('Exported $name'), findsOneWidget);
    expect(find.text(dir.path), findsOneWidget);
    final file = File('${dir.path}/Books/$name');
    expect(
      await tester.runAsync(file.readAsString),
      contains('> exported words'),
    );
    await exportNow();
    expect(asked, 1);
  });

  testWidgets(
    'the Auto-sync switch asks for a folder, turns on and writes once',
    (tester) async {
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('bk_autosync_ui'),
      ))!;
      addTearDown(() => tester.runAsync(() => dir.delete(recursive: true)));
      final h = ReaderHarness(
        FakeBookDocument(contentTop: 10, contentBottom: 510),
      );
      await h.pump(
        tester,
        size: const Size(400, 800),
        overrides: [
          exportFolderProvider.overrideWith(
            (ref) async => DesktopExportFolder(
              settings: h.db.settings,
              pickDirectory: () async => dir.path,
            ),
          ),
          annotationExporterProvider.overrideWith(
            (ref) async => AnnotationExporter(
              db: h.db,
              outline: (_) async =>
                  (outline: const <OutlineItem>[], fixedLayout: false),
            ),
          ),
        ],
      );
      await tester.tapAt(const Offset(200, 150));
      await h.settle(tester, rounds: 3);
      await tester.tap(find.byKey(const Key('sheet.annotations')));
      await h.settle(tester, rounds: 6);
      await tester.tap(find.byKey(const Key('export.autoSync')));
      await h.settle(tester, rounds: 20);
      expect(
        await tester.runAsync(
          () => h.db.settings.get(SettingsKeys.notesAutoSync),
        ),
        'true',
      );
      expect(find.text(dir.path), findsOneWidget);
      expect(
        tester.getSemantics(find.byKey(const Key('export.autoSync'))),
        matchesSemantics(
          isToggled: true,
          hasToggledState: true,
          label: 'Auto-sync',
        ),
      );
      final name = '${FakeBookDocument().title}.md';
      expect(find.text('Exported $name'), findsOneWidget);
    },
  );
}
