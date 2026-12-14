import 'dart:io';

import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:boooookkkss/features/annotations/exporter.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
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
      final md = await File('${dir.path}/Emma.md').readAsString();
      expect(md, startsWith('---\ntitle: "Emma"\nauthor: "Jane Austen"\n'));
      expect(md, contains('book_id: "${emma.id}"'));
      expect(
        md,
        contains('### Chapter One\n\n> handsome, clever, and rich\n\nHmm.\n'),
      );
      expect(md, contains('notes: 1'));
      expect(dir.listSync().map((f) => f.uri.pathSegments.last), ['Emma.md']);

      // A second export replaces the file.
      await highlight(emma, 'second');
      await exporter.exportBook(emma.id, DirectoryExportTarget(dir.path));
      expect(
        await File('${dir.path}/Emma.md').readAsString(),
        contains('> second'),
      );
      expect(dir.listSync(), hasLength(1));
    },
  );

  test('export all: only books with annotations; a later book with the same '
      'title gets the author', () async {
    final a = await book('a', 'Emma', author: 'Jane Austen');
    await book('b', 'Nothing here');
    final c = await book('c', 'Emma', author: 'Someone Else');
    await highlight(a, 'one');
    await highlight(c, 'two');
    final n = await exporter.exportAll(DirectoryExportTarget(dir.path));
    expect(n, 2);
    final names = dir.listSync().map((f) => f.uri.pathSegments.last).toSet();
    expect(names, {'Emma.md', 'Emma - Someone Else.md'});
    expect(
      await File('${dir.path}/Emma - Someone Else.md').readAsString(),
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
}
