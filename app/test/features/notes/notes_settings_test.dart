import 'dart:io';

import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/notes/notes_settings.dart';
import 'package:data/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late NotesSettings notes;

  setUp(() {
    db = AppDatabase.inMemory();
    notes = NotesSettings(db.settings);
  });
  tearDown(() => db.close());

  group('settings carry over from Phase 5', () {
    test('old keys only: the new ones are copied, the old ones stay', () async {
      await db.settings.put(SettingsKeys.annotationsExportFolder, 'D:/Notes');
      await db.settings.put(SettingsKeys.annotationsAutoSync, 'true');
      expect(await notes.folder(), 'D:/Notes');
      expect(await notes.autoSync(), isTrue);
      expect(await db.settings.get(SettingsKeys.notesFolder), 'D:/Notes');
      expect(await db.settings.get(SettingsKeys.notesAutoSync), 'true');
      expect(
        await db.settings.get(SettingsKeys.annotationsExportFolder),
        'D:/Notes',
      );
    });

    test('both: the new keys win and nothing is overwritten', () async {
      await db.settings.put(SettingsKeys.annotationsExportFolder, 'D:/Old');
      await db.settings.put(SettingsKeys.annotationsAutoSync, 'true');
      await db.settings.put(SettingsKeys.notesFolder, 'D:/New');
      await db.settings.put(SettingsKeys.notesAutoSync, 'false');
      expect(await notes.folder(), 'D:/New');
      expect(await notes.autoSync(), isFalse);
      expect(await db.settings.get(SettingsKeys.notesFolder), 'D:/New');
      expect(await db.settings.get(SettingsKeys.notesAutoSync), 'false');
    });

    test(
      'a switched-off auto-sync is carried over as off, not as unset',
      () async {
        await db.settings.put(SettingsKeys.annotationsAutoSync, 'false');
        expect(await notes.autoSync(), isFalse);
        expect(await db.settings.get(SettingsKeys.notesAutoSync), 'false');
      },
    );

    test('neither: no folder, auto-sync off, nothing written', () async {
      expect(await notes.folder(), isNull);
      expect(await notes.autoSync(), isFalse);
      expect(await db.settings.get(SettingsKeys.notesFolder), isNull);
      expect(await db.settings.get(SettingsKeys.notesAutoSync), isNull);
      expect(await notes.layoutVersion(), 1);
    });

    test('new writes go to the new keys only', () async {
      await notes.setFolder('D:/Vault');
      await notes.setAutoSync(true);
      await notes.setLayoutVersion(2);
      expect(await db.settings.get(SettingsKeys.notesFolder), 'D:/Vault');
      expect(await db.settings.get(SettingsKeys.notesAutoSync), 'true');
      expect(await db.settings.get(SettingsKeys.notesLayoutVersion), '2');
      expect(
        await db.settings.get(SettingsKeys.annotationsExportFolder),
        isNull,
      );
      expect(await notes.layoutVersion(), 2);
    });

    test('watchAutoSync sees the copied value and later changes', () async {
      await db.settings.put(SettingsKeys.annotationsAutoSync, 'true');
      final seen = <bool>[];
      final sub = notes.watchAutoSync().listen(seen.add);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await notes.setAutoSync(false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await sub.cancel();
      expect(seen, [true, false]);
    });

    test('the desktop folder reads the old key through the fallback', () async {
      await db.settings.put(SettingsKeys.annotationsExportFolder, 'D:/Old');
      final t = await DesktopExportFolder(settings: db.settings).current();
      expect(t?.label, 'D:/Old');
    });
  });

  group('DirectoryExportTarget', () {
    late Directory dir;
    late DirectoryExportTarget target;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bk_notes_target');
      target = DirectoryExportTarget(dir.path);
    });
    tearDown(() => dir.delete(recursive: true));

    test('subfolder creates the folder and writes into it', () async {
      final books = await target.subfolder('Books');
      await books.write('Emma.md', '# Emma\n');
      expect(File('${dir.path}/Books/Emma.md').readAsStringSync(), '# Emma\n');
      expect(books.label, endsWith('Books'));
      // Asking again is fine and keeps the files.
      expect(await (await target.subfolder('Books')).list(), ['Emma.md']);
    });

    test('list returns files only, never temp files or folders', () async {
      await target.write('a.md', 'a');
      await target.subfolder('Books');
      File('${dir.path}/half.md.tmp').writeAsStringSync('x');
      expect(await target.list(), ['a.md']);
    });

    test('list of a folder that is not there is empty', () async {
      expect(await DirectoryExportTarget('${dir.path}/nope').list(), isEmpty);
    });

    test('read returns the text, or null for a missing file', () async {
      await target.write('a.md', 'héllo ✓');
      expect(await target.read('a.md'), 'héllo ✓');
      expect(await target.read('missing.md'), isNull);
    });

    test('delete removes the file; a missing file is not an error', () async {
      await target.write('a.md', 'a');
      await target.delete('a.md');
      await target.delete('a.md');
      expect(await target.list(), isEmpty);
    });

    test('a write leaves no temp file behind', () async {
      final books = await target.subfolder('Books');
      for (var i = 0; i < 5; i++) {
        await books.write('Emma.md', 'v$i');
      }
      final names = Directory('${dir.path}/Books')
          .listSync()
          .map((e) => e.path.split(Platform.pathSeparator).last);
      expect(names, ['Emma.md']);
    });
  });

  group('SafExportTarget', () {
    const tree =
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FVault';
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('boooookkkss/saf'), (
            call,
          ) async {
            calls.add(call);
            return switch (call.method) {
              'list' => <String>['Emma.md'],
              'readFile' => 'text',
              _ => null,
            };
          });
    });
    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('boooookkkss/saf'),
            null,
          ),
    );

    test('subfolder makes the folder and later calls carry its path', () async {
      final books = await SafExportTarget(tree).subfolder('Books');
      expect(calls.single.method, 'mkdir');
      expect(calls.single.arguments, {'uri': tree, 'name': 'Books'});
      expect(books.label, 'Documents/Vault/Books');
      await books.write('Emma.md', '# Emma\n');
      expect(calls.last.method, 'writeFile');
      expect(calls.last.arguments, {
        'uri': tree,
        'path': ['Books'],
        'name': 'Emma.md',
        'content': '# Emma\n',
      });
    });

    test('list, read and delete name the folder and the file', () async {
      final books = SafExportTarget(tree, path: const ['Books']);
      expect(await books.list(), ['Emma.md']);
      expect(await books.read('Emma.md'), 'text');
      await books.delete('Emma.md');
      expect(
        [for (final c in calls) c.method],
        ['list', 'readFile', 'deleteFile'],
      );
      expect(calls.last.arguments, {
        'uri': tree,
        'path': ['Books'],
        'name': 'Emma.md',
      });
    });
  });
}
