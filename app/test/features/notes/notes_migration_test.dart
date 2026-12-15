import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:boooookkkss/features/notes/notes_migration.dart';
import 'package:boooookkkss/features/notes/notes_settings.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_export_target.dart';

void main() {
  late AppDatabase db;
  late AnnotationExporter exporter;
  late NotesSettings settings;
  late NotesMigration migration;

  setUp(() {
    db = AppDatabase.inMemory();
    settings = NotesSettings(db.settings);
    exporter = AnnotationExporter(
      db: db,
      outline: (id) async =>
          (outline: const <OutlineItem>[], fixedLayout: false),
      clock: () => DateTime.utc(2026, 12, 15),
    );
    migration = NotesMigration(db: db, exporter: exporter, settings: settings);
  });
  tearDown(() => db.close());

  Future<Book> book(String hash, String title) => db.books.ensureOpened(
    partialHash: hash,
    format: BookFormat.epub,
    localPath: 'C:/books/$hash.epub',
    sizeBytes: 1,
    title: title,
  );

  Future<void> highlight(Book b, String quote) => db.annotations.add(
    bookId: b.id,
    kind: AnnotationKind.highlight,
    range: TextRange(
      start: Anchor(bookId: b.id, chapter: 0, offset: 5),
      end: Anchor(bookId: b.id, chapter: 0, offset: 5 + quote.length),
      quote: quote,
    ),
  );

  /// What Phase 5 wrote flat in the folder.
  String flat(String bookId, String title) =>
      '---\ntitle: "$title"\nauthor: ""\ntags: []\nbook_id: "$bookId"\nformat: epub\n'
      'exported: 2026-12-01T00:00:00.000Z\nhighlights: 1\nnotes: 0\nbookmarks: 0\n---\n\n# $title\n';

  test('our flat file is exported into Books/ and then deleted', () async {
    final emma = await book('e', 'Emma');
    await highlight(emma, 'handsome');
    final notes = MemoryExportTarget();
    await notes.write('Emma.md', flat(emma.id, 'Emma'));

    final r = await migration.run(notes);
    expect(r.moved, 1);
    expect(r.failures, isEmpty);
    expect(await notes.list(), isEmpty); // the flat file is gone
    final md = notes.folder('Books')!.files['Emma.md']!;
    expect(md, contains('book_id: "${emma.id}"'));
    expect(md, contains('> handsome')); // a fresh export, not a copy
    expect(await settings.layoutVersion(), 2);
  });

  test(
    'files that are not ours stay: no book_id, an unknown one, no frontmatter, '
    'other extensions and folders',
    () async {
      final emma = await book('e', 'Emma');
      final notes = MemoryExportTarget();
      await notes.write('Emma.md', flat(emma.id, 'Emma'));
      await notes.write('Diary.md', '---\ntitle: "Diary"\n---\n\nhello\n');
      await notes.write('Other.md', flat('not-in-this-library', 'Other'));
      await notes.write('Plain.md', '# no frontmatter\n');
      await notes.write('data.json', '{"book_id": "${emma.id}"}');
      await notes.write(
        'Quoted.md',
        'text\n---\nbook_id: "${emma.id}"\n---\n', // not frontmatter
      );
      (await notes.subfolder('Elsewhere')).write('x.md', flat(emma.id, 'X'));

      final r = await migration.run(notes);
      expect(r.moved, 1);
      expect((await notes.list()).toSet(), {
        'Diary.md',
        'Other.md',
        'Plain.md',
        'data.json',
        'Quoted.md',
      });
      expect(notes.folder('Elsewhere')!.files.keys, ['x.md']);
      expect(notes.folder('Books')!.files.keys, ['Emma.md']);
    },
  );

  test(
    'a failing export keeps the original and the next start tries again',
    () async {
      final emma = await book('e', 'Emma');
      final notes = _FailingBooks();
      await notes.write('Emma.md', flat(emma.id, 'Emma'));

      final r = await migration.run(notes);
      expect(r.moved, 0);
      expect(r.failures, hasLength(1));
      expect(await notes.list(), ['Emma.md']);
      expect(await settings.layoutVersion(), 1);

      notes.fail = false;
      final again = await migration.run(notes);
      expect(again.moved, 1);
      expect(await notes.list(), isEmpty);
      expect(await settings.layoutVersion(), 2);
    },
  );

  test('one failure does not stop the others', () async {
    final a = await book('a', 'Alpha');
    final b = await book('b', 'Beta');
    final notes = _FailingBooks(failOn: 'Alpha.md');
    await notes.write('Alpha.md', flat(a.id, 'Alpha'));
    await notes.write('Beta.md', flat(b.id, 'Beta'));
    final r = await migration.run(notes);
    expect(r.moved, 1);
    expect(r.failures, hasLength(1));
    expect(await notes.list(), ['Alpha.md']);
    expect(await settings.layoutVersion(), 1);
  });

  test('a second run changes nothing', () async {
    final emma = await book('e', 'Emma');
    final notes = MemoryExportTarget();
    await notes.write('Emma.md', flat(emma.id, 'Emma'));
    await migration.run(notes);
    // Someone puts a flat file back: the version says it is done, so it is left alone.
    await notes.write('Emma.md', flat(emma.id, 'Emma'));
    final r = await migration.run(notes);
    expect(r.moved, 0);
    expect(r.skipped, isTrue);
    expect(await notes.list(), ['Emma.md']);
  });

  test('two flat files of one book both move', () async {
    final emma = await book('e', 'Emma');
    final notes = MemoryExportTarget();
    await notes.write('Emma.md', flat(emma.id, 'Emma'));
    await notes.write('Emma (old).md', flat(emma.id, 'Emma'));
    final r = await migration.run(notes);
    expect(r.moved, 2);
    expect(await notes.list(), isEmpty);
    expect(notes.folder('Books')!.files.keys, ['Emma.md']);
  });

  test('picking another folder starts the migration over', () async {
    await settings.setFolder('D:/One');
    await settings.setLayoutVersion(2);
    await settings.setFolder(
      'D:/One',
    ); // the same folder again: nothing changes
    expect(await settings.layoutVersion(), 2);
    await settings.setFolder('D:/Two');
    expect(await settings.layoutVersion(), 1);
  });

  group('bookIdOf', () {
    test('reads the id from the frontmatter', () {
      expect(
        bookIdOf('---\ntitle: "A"\nbook_id: "abc-123"\n---\n# A'),
        'abc-123',
      );
    });

    test('CRLF line ends and a byte-order mark are fine', () {
      expect(bookIdOf('\uFEFF---\r\nbook_id: "x"\r\n---\r\n'), 'x');
    });

    test('escaped quotes and backslashes are undone', () {
      expect(
        bookIdOf(
          r'---'
          '\n'
          r'book_id: "a\"b\\c"'
          '\n'
          r'---',
        ),
        r'a"b\c',
      );
    });

    test(
      'not frontmatter: later in the file, after the closing line, or unquoted',
      () {
        expect(bookIdOf('hello\n---\nbook_id: "x"\n---\n'), isNull);
        expect(bookIdOf('---\ntitle: "A"\n---\nbook_id: "x"\n'), isNull);
        expect(bookIdOf('---\nbook_id: x\n---\n'), isNull);
        expect(bookIdOf(''), isNull);
      },
    );
  });

  group('at start', () {
    late ProviderContainer container;
    late MemoryExportTarget notes;

    Future<void> start({bool failing = false}) async {
      notes = failing ? _FailingBooks() : MemoryExportTarget();
      container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          annotationExporterProvider.overrideWith((ref) async => exporter),
          exportFolderProvider.overrideWith((ref) async => _Folder(notes)),
          notesMigrationDelayProvider.overrideWithValue(Duration.zero),
        ],
      );
      addTearDown(container.dispose);
    }

    test(
      'with a folder set the flat files move; without one nothing runs',
      () async {
        final emma = await book('e', 'Emma');
        await start();
        await notes.write('Emma.md', flat(emma.id, 'Emma'));
        container.listen(notesMigrationProvider, (_, _) {});
        expect(await container.read(notesMigrationProvider.future), isNull);
        expect(await notes.list(), ['Emma.md']);

        await settings.setFolder('D:/Notes');
        final r = await _until(container, notesMigrationProvider);
        expect(r?.moved, 1);
        expect(await notes.list(), isEmpty);
        expect(container.read(autoSyncErrorProvider), isNull);
      },
    );

    test('a failure is shown once and the flat file stays', () async {
      final emma = await book('e', 'Emma');
      await start(failing: true);
      await notes.write('Emma.md', flat(emma.id, 'Emma'));
      await settings.setFolder('D:/Notes');
      container.listen(notesMigrationProvider, (_, _) {});
      final r = await _until(container, notesMigrationProvider);
      expect(r?.failures, hasLength(1));
      expect(container.read(autoSyncErrorProvider), contains('Books/'));
      expect(await notes.list(), ['Emma.md']);
    });
  });

  group('on disk', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('bk_mig'));
    tearDown(() => dir.delete(recursive: true));

    test('the Phase 5 layout becomes the Phase 6 layout', () async {
      final emma = await book('e', 'Emma');
      await highlight(emma, 'handsome');
      File('${dir.path}/Emma.md').writeAsStringSync(flat(emma.id, 'Emma'));
      File('${dir.path}/readme.txt').writeAsStringSync('hi');
      Directory('${dir.path}/Archive').createSync();
      File('${dir.path}/Archive/Emma.md')
          .writeAsStringSync(flat(emma.id, 'Emma'));

      final r = await migration.run(DirectoryExportTarget(dir.path));
      expect(r.moved, 1);
      expect(File('${dir.path}/Emma.md').existsSync(), isFalse);
      expect(
        File('${dir.path}/Books/Emma.md').readAsStringSync(),
        contains('> handsome'),
      );
      expect(File('${dir.path}/readme.txt').existsSync(), isTrue);
      expect(File('${dir.path}/Archive/Emma.md').existsSync(), isTrue);
      expect(
        Directory('${dir.path}/Books')
            .listSync()
            .map((e) => e.path.split(Platform.pathSeparator).last),
        ['Emma.md'],
      ); // no temp file left
    });
  });
}

/// A notes folder whose `Books/` refuses writes while [fail] is set (or for the file [failOn]).
class _FailingBooks extends MemoryExportTarget {
  _FailingBooks({this.failOn});

  var fail = true;
  final String? failOn;
  late final _books = _Books(this);

  @override
  Future<ExportTarget> subfolder(String name) async =>
      name == 'Books' ? _books : super.subfolder(name);
}

class _Books extends MemoryExportTarget {
  _Books(this.root) : super('books');

  final _FailingBooks root;

  @override
  Future<void> write(String fileName, String content) {
    if (root.failOn != null ? fileName == root.failOn : root.fail) {
      throw const FileSystemException('disk full');
    }
    return super.write(fileName, content);
  }
}

final class _Folder implements ExportFolder {
  _Folder(this.target);

  final ExportTarget target;

  @override
  Future<ExportTarget?> current() async => target;

  @override
  Future<ExportTarget?> pick() async => target;
}

/// The value [provider] settles on once the folder setting has been read (a null from before it was set is skipped).
Future<MigrationResult?> _until(
  ProviderContainer c,
  FutureProvider<MigrationResult?> provider,
) async {
  for (var i = 0; i < 100; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final v = c.read(provider).value;
    if (v != null) return v;
  }
  return null;
}
