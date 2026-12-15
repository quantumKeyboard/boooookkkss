import 'dart:io';

import 'package:boooookkkss/features/annotations/annotation_actions.dart';
import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reader/fakes.dart';

void main() {
  late AppDatabase db;
  late Directory dir;

  /// Where the annotation files land: `<notes folder>/Books`.
  Directory books() => Directory('${dir.path}/Books');
  late AnnotationExporter exporter;

  setUp(() async {
    db = AppDatabase.inMemory();
    dir = await Directory.systemTemp.createTemp('bk_export');
    exporter = AnnotationExporter(
      db: db,
      outline: (id) async => (
        outline: [
          OutlineItem(
            level: 0,
            title: 'Chapter One',
            target: Anchor(bookId: id, chapter: 0, offset: 0),
          ),
        ],
        fixedLayout: false,
      ),
      clock: () => DateTime.utc(2026, 12, 15),
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<Book> book(String hash, String title, {String? author}) =>
      db.books.ensureOpened(
        partialHash: hash,
        format: BookFormat.epub,
        localPath: 'C:/books/$hash.epub',
        sizeBytes: 1,
        title: title,
        author: author,
      );

  Future<void> highlight(Book b, String quote, {String? note}) =>
      db.annotations.add(
        bookId: b.id,
        kind: note == null ? AnnotationKind.highlight : AnnotationKind.note,
        note: note,
        range: TextRange(
          start: Anchor(bookId: b.id, chapter: 0, offset: 5),
          end: Anchor(bookId: b.id, chapter: 0, offset: 5 + quote.length),
          quote: quote,
        ),
      );

  test(
    'one book: frontmatter, quote, note and location, written whole',
    () async {
      final emma = await book('e', 'Emma', author: 'Jane Austen');
      await highlight(emma, 'handsome, clever, and rich', note: 'Hmm.');
      final name = await exporter.exportBook(
        emma.id,
        DirectoryExportTarget(dir.path),
      );
      expect(name, 'Emma.md');
      final md = await File('${dir.path}/Books/Emma.md').readAsString();
      expect(md, startsWith('---\ntitle: "Emma"\nauthor: "Jane Austen"\n'));
      expect(md, contains('book_id: "${emma.id}"'));
      expect(
        md,
        contains('### Chapter One\n\n> handsome, clever, and rich\n\nHmm.\n'),
      );
      expect(md, contains('notes: 1'));
      expect(books().listSync().map((f) => f.uri.pathSegments.last), [
        'Emma.md',
      ]);
      expect(
        dir.listSync().map((f) => f.path.split(Platform.pathSeparator).last),
        ['Books'],
      );

      // A second export replaces the file.
      await highlight(emma, 'second');
      await exporter.exportBook(emma.id, DirectoryExportTarget(dir.path));
      expect(
        await File('${dir.path}/Books/Emma.md').readAsString(),
        contains('> second'),
      );
      expect(books().listSync(), hasLength(1));
    },
  );

  test('export all rewrites the file of a book whose last annotation was '
      'deleted, and still skips books that never had one', () async {
    final emma = await book('e', 'Emma');
    await book('b', 'Nothing here');
    await highlight(emma, 'to be deleted');
    expect(await exporter.exportAll(DirectoryExportTarget(dir.path)), 1);
    final file = File('${dir.path}/Books/Emma.md');
    expect(await file.readAsString(), contains('> to be deleted'));

    final live = await db.annotations.watchBook(emma.id).first;
    await db.annotations.delete(live.single.id);
    expect(await exporter.exportAll(DirectoryExportTarget(dir.path)), 1);
    final md = await file.readAsString();
    expect(md, isNot(contains('to be deleted')));
    expect(md, contains('notes: 0'));
    expect(books().listSync(), hasLength(1), reason: 'no file for the other');
  });

  test('export all: only books with annotations; a later book with the same '
      'title gets the author', () async {
    final a = await book('a', 'Emma', author: 'Jane Austen');
    await book('b', 'Nothing here');
    final c = await book('c', 'Emma', author: 'Someone Else');
    await highlight(a, 'one');
    await highlight(c, 'two');
    final n = await exporter.exportAll(DirectoryExportTarget(dir.path));
    expect(n, 2);
    final names = books()
        .listSync()
        .map((f) => f.uri.pathSegments.last)
        .toSet();
    expect(names, {'Emma.md', 'Emma - Someone Else.md'});
    expect(
      await File('${dir.path}/Books/Emma - Someone Else.md').readAsString(),
      contains('> two'),
    );
  });

  test('the folder is picked once and remembered', () async {
    var asked = 0;
    final folder = DesktopExportFolder(
      settings: db.settings,
      pickDirectory: () async {
        asked++;
        return dir.path;
      },
    );
    expect(await folder.current(), isNull);
    expect((await folder.pick())!.label, dir.path);
    expect((await folder.current())!.label, dir.path);
    expect(asked, 1);
    expect(
      await DesktopExportFolder(
        settings: db.settings,
        pickDirectory: () async => null,
      ).pick(),
      isNull,
    );
    expect((await folder.current())!.label, dir.path);
  });

  group('full text (T518, T519)', () {
    // Chapter c: "c<c>w0 c<c>w1 …", 4,000 units each.
    String chapter(int c) =>
        List.generate(800, (i) => 'c${c}w$i').join(' ').substring(0, 4000);
    final doc = FakeBookDocument(
      chapters: 4,
      pagesPerChapter: 40,
      text: chapter,
    );

    AnnotationExporter withText({bool fail = false}) => AnnotationExporter(
      db: db,
      outline: (id) async =>
          (outline: const <OutlineItem>[], fixedLayout: false),
      fullText: (id, annotations) async {
        if (fail) throw StateError('book not on this device');
        return readFullTexts(doc, annotations);
      },
      clock: () => DateTime.utc(2026, 12, 15),
    );

    Future<Annotation> add(Book b, int c1, int s, int c2, int e) async {
      final range = await captureRange(
        doc,
        Anchor(bookId: b.id, chapter: c1, offset: s),
        Anchor(bookId: b.id, chapter: c2, offset: e),
      );
      return db.annotations.add(
        bookId: b.id,
        kind: AnnotationKind.highlight,
        range: range,
      );
    }

    test('a 3,000-unit highlight exports in full (its stored quote is cut at '
        '1,000)', () async {
      final b = await book('l', 'Long');
      final a = await add(b, 1, 100, 1, 3100);
      expect(a.range.quote!.length, maxQuoteLength);
      await withText().exportBook(b.id, DirectoryExportTarget(dir.path));
      final md = await File('${dir.path}/Books/Long.md').readAsString();
      final full = chapter(1).substring(100, 3100);
      expect(md, contains('> $full'));
      expect(md, isNot(contains('…')));
    });

    test('a highlight from the end of chapter 2 into chapter 3 exports both '
        'parts', () async {
      final b = await book('x', 'Cross');
      await add(b, 2, 3980, 3, 25);
      await withText().exportBook(b.id, DirectoryExportTarget(dir.path));
      final md = await File('${dir.path}/Books/Cross.md').readAsString();
      expect(md, contains('> ${chapter(2).substring(3980).trim()}\n>\n'));
      expect(md, contains('> ${chapter(3).substring(0, 25).trim()}\n'));
    });

    test(
      'when the book cannot be read, the stored quote is exported with …',
      () async {
        final b = await book('f', 'Fallback');
        final a = await add(b, 1, 0, 1, 2000);
        await withText(fail: true)
            .exportBook(b.id, DirectoryExportTarget(dir.path));
        final md = await File('${dir.path}/Books/Fallback.md').readAsString();
        expect(md, contains('> ${a.range.quote!.trim()}…'));
      },
    );

    test('short highlights are not read again', () async {
      final b = await book('s', 'Short');
      await add(b, 0, 10, 0, 40);
      var asked = 0;
      final exporter = AnnotationExporter(
        db: db,
        outline: (id) async =>
            (outline: const <OutlineItem>[], fixedLayout: false),
        fullText: (id, annotations) async {
          asked++;
          return {};
        },
      );
      await exporter.exportBook(b.id, DirectoryExportTarget(dir.path));
      expect(asked, 0);
    });
  });

  test(
    'exports never overlap: manual and auto-sync share one queue (T523)',
    () async {
      final a = await book('q1', 'One');
      final b = await book('q2', 'Two');
      await highlight(a, 'one');
      await highlight(b, 'two');
      final target = _SlowTarget();
      await Future.wait([
        exporter.exportBook(a.id, target),
        exporter.exportAll(target),
        exporter.exportBook(b.id, target),
      ]);
      expect(target.maxInFlight, 1);
      expect(target.writes, ['One.md', 'One.md', 'Two.md', 'Two.md']);
    },
  );
}

/// The notes folder whose `Books/` is slow and counts concurrent writes.
final class _SlowTarget implements ExportTarget {
  final writes = <String>[];
  var _inFlight = 0;
  var maxInFlight = 0;
  late final _books = _SlowBooks(this);

  @override
  String get label => 'slow';

  @override
  Future<ExportTarget> subfolder(String name) async {
    expect(name, 'Books');
    return _books;
  }

  @override
  Future<void> write(String fileName, String content) =>
      throw StateError('annotation files belong in Books/');

  @override
  Future<List<String>> list() async => const [];

  @override
  Future<String?> read(String name) async => null;

  @override
  Future<void> delete(String name) async {}
}

final class _SlowBooks extends _SlowTarget {
  _SlowBooks(this.root);

  final _SlowTarget root;

  @override
  Future<void> write(String fileName, String content) async {
    root._inFlight++;
    if (root._inFlight > root.maxInFlight) root.maxInFlight = root._inFlight;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    root.writes.add(fileName);
    root._inFlight--;
  }
}
