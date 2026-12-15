import 'dart:async';
import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_providers.dart';
import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:boooookkkss/features/notes/vocab_exporter.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_export_target.dart';

void main() {
  late AppDatabase db;
  late AnnotationExporter books;
  late VocabExporter vocab;
  late MemoryExportTarget notes;
  late String persuasion;
  late String emma;

  Future<String> book(String hash, String title, DateTime added) async {
    final b = await db.books.ensureOpened(
      partialHash: hash,
      format: BookFormat.epub,
      localPath: '/$hash.epub',
      sizeBytes: 1,
      title: title,
    );
    return b.id;
  }

  Future<VocabCard> save(
    String bookId,
    String word,
    String lemma,
    String sentence, {
    int offset = 10,
  }) => db.vocab.add(
    word: word,
    lemma: lemma,
    bookId: bookId,
    sentence: sentence,
    range: TextRange(
      start: Anchor(bookId: bookId, chapter: 2, offset: offset),
      end: Anchor(bookId: bookId, chapter: 2, offset: offset + word.length),
      quote: word,
    ),
    snapshot: VocabSnapshot(
      senses: [
        VocabSense(pos: 'verb', gloss: 'move fast', synonyms: ['dash']),
      ],
    ),
  );

  setUp(() async {
    db = AppDatabase.inMemory();
    notes = MemoryExportTarget('notes');
    books = AnnotationExporter(
      db: db,
      outline: (_) async =>
          (outline: const <OutlineItem>[], fixedLayout: false),
    );
    vocab = VocabExporter(
      db: db,
      books: books,
      clock: () => DateTime.utc(2026, 12, 15),
    );
    persuasion = await book('h1', 'Persuasion', DateTime.utc(2026));
    emma = await book('h2', 'Emma', DateTime.utc(2026, 2));
  });

  tearDown(() => db.close());

  test('a note per lemma, in Vocabulary/, named by the lemma', () async {
    await save(persuasion, 'ran', 'run', 'He ran to the gate.');
    await save(persuasion, 'Gardens', 'garden', 'The Gardens were green.');
    final count = await vocab.exportAll(notes);
    expect(count, 2);
    final folder = notes.folder('Vocabulary')!;
    expect(folder.files.keys.toSet(), {'run.md', 'garden.md'});
    expect(folder.files['run.md'], contains('> He **ran** to the gate.'));
    expect(folder.files['run.md'], contains('word: "run"'));
    expect(notes.files, isEmpty); // nothing at the root
  });

  test('two books: one file, two blocks, two links', () async {
    await save(persuasion, 'ran', 'run', 'He ran to the gate.');
    await save(emma, 'running', 'run', 'Running is fun.');
    await vocab.exportWord('run', notes);
    final text = notes.folder('Vocabulary')!.files['run.md']!;
    expect('> '.allMatches(text).length, 2);
    expect(text, contains('[[Persuasion]]'));
    expect(text, contains('[[Emma]]'));
    expect(text, contains('books: ["[[Persuasion]]", "[[Emma]]"]'));
  });

  test('links are the names of the files in Books/', () async {
    // Two books with one title: the later one gets the suffix, in Books/ and in the link.
    final twin = await db.books.ensureOpened(
      partialHash: 'h3',
      format: BookFormat.epub,
      localPath: '/h3.epub',
      sizeBytes: 1,
      title: 'Persuasion',
      author: 'Someone Else',
    );
    await save(persuasion, 'ran', 'run', 'He ran.');
    await save(twin.id, 'run', 'run', 'A run.', offset: 3);
    final names = await books.bookNoteNames();
    await vocab.exportWord('run', notes);
    final text = notes.folder('Vocabulary')!.files['run.md']!;
    for (final id in [persuasion, twin.id]) {
      final name = names[id]!.replaceAll(RegExp(r'\.md$'), '');
      expect(text, contains('[[$name]]'));
    }
    expect(names[persuasion], isNot(names[twin.id]));
    // And Books/ really has those files once the books are exported.
    await db.annotations.add(
      bookId: twin.id,
      kind: AnnotationKind.highlight,
      range: TextRange(
        start: Anchor(bookId: twin.id, chapter: 0, offset: 0),
        end: Anchor(bookId: twin.id, chapter: 0, offset: 2),
        quote: 'ab',
      ),
    );
    await books.exportAll(notes);
    expect(notes.folder('Books')!.files.keys, contains(names[twin.id]));
  });

  test(
    'removing the last card deletes the file; another card keeps it',
    () async {
      final a = await save(persuasion, 'ran', 'run', 'He ran.');
      final b = await save(emma, 'run', 'run', 'A run.', offset: 3);
      await vocab.exportWord('run', notes);
      final folder = notes.folder('Vocabulary')!;
      await db.vocab.delete(a.id);
      await vocab.exportWord('run', notes);
      expect(folder.files['run.md'], isNot(contains('He ')));
      expect(folder.files['run.md'], contains('A **run**.'));
      await db.vocab.delete(b.id);
      await vocab.exportWord('run', notes);
      expect(folder.files, isEmpty);
      // A word that never existed: nothing happens, nothing throws.
      await vocab.exportWord('nothing', notes);
    },
  );

  test('other files in the notes folder are never touched', () async {
    final folder = await notes.subfolder('Vocabulary');
    await folder.write('my own note.md', 'mine');
    await notes.write('Persuasion.md', 'flat');
    await save(persuasion, 'ran', 'run', 'He ran.');
    await vocab.exportAll(notes);
    expect(notes.folder('Vocabulary')!.files['my own note.md'], 'mine');
    expect(notes.files['Persuasion.md'], 'flat');
  });

  test('a book that cannot be opened still exports with Part N', () async {
    final failing = VocabExporter(
      db: db,
      books: AnnotationExporter(
        db: db,
        outline: (_) async => throw StateError('not on this device'),
      ),
    );
    await save(persuasion, 'ran', 'run', 'He ran.');
    await failing.exportWord('run', notes);
    expect(notes.folder('Vocabulary')!.files['run.md'], contains('Part 3'));
  });

  test('exports share the books exporter queue: one at a time', () async {
    await save(persuasion, 'ran', 'run', 'He ran.');
    final order = <String>[];
    final slow = Completer<void>();
    final first = books.serial(() async {
      order.add('books start');
      await slow.future;
      order.add('books end');
    });
    final second = vocab
        .exportWord('run', notes)
        .then((_) => order.add('word'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(order, ['books start']);
    slow.complete();
    await first;
    await second;
    expect(order, ['books start', 'books end', 'word']);
  });

  group('auto-sync', () {
    test('words follow the switch: written within a debounce, deleted with the last card', () async {
      final dir = await Directory.systemTemp.createTemp('bk_vocab_sync');
      addTearDown(() => dir.delete(recursive: true));
      await db.settings.put(SettingsKeys.notesFolder, dir.path);
      await db.settings.put(SettingsKeys.notesAutoSync, 'true');
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWith((ref) async => db),
          exportFolderProvider.overrideWith(
            (ref) async => DesktopExportFolder(settings: db.settings),
          ),
          annotationExporterProvider.overrideWith((ref) async => books),
        ],
      );
      addTearDown(container.dispose);
      container.listen(annotationAutoSyncProvider, (_, _) {});
      for (var i = 0; i < 50; i++) {
        if (container.read(autoSyncEnabledProvider).value == true) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await container.read(annotationAutoSyncProvider.future);

      final file = File('${dir.path}/Vocabulary/run.md');
      Future<void> until(bool Function() ok) async {
        final watch = Stopwatch()..start();
        while (watch.elapsed < const Duration(seconds: 5)) {
          if (ok()) return;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        fail('not within 5 s');
      }

      final card = await save(persuasion, 'ran', 'run', 'He ran to the gate.');
      await until(() => file.existsSync());
      expect(file.readAsStringSync(), contains('**ran**'));
      await db.vocab.delete(card.id);
      await until(() => !file.existsSync());
    });

    test(
      'changes are debounced per lemma and flush writes them at once',
      () async {
        final changes = StreamController<String>();
        addTearDown(changes.close);
        final written = <String>[];
        final sync = AnnotationAutoSync(
          changes: changes.stream,
          write: (lemma) async => written.add(lemma),
          debounce: const Duration(milliseconds: 300),
        );
        addTearDown(sync.dispose);
        changes
          ..add('run')
          ..add('run')
          ..add('garden');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(written, isEmpty);
        await sync.flush(); // the app is going to the background
        expect(written.toSet(), {'run', 'garden'});
        expect(written, hasLength(2)); // run once, not twice
      },
    );
  });
}
