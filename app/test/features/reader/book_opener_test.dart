import 'dart:io';

import 'package:boooookkkss/features/reader/book_opener.dart';
import 'package:boooookkkss/features/reader/supported_formats.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

final _fixtures = '${Directory.current.parent.path}/fixtures';

void main() {
  late AppDatabase db;
  late Directory dir;

  setUp(() async {
    db = AppDatabase.inMemory();
    dir = await Directory.systemTemp.createTemp('bk_opener');
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  EngineBookOpener opener(FakeReaderEngine engine, {required bool copy}) =>
      EngineBookOpener(
        engine: engine,
        books: db.books,
        booksDir: '${dir.path}/books',
        copyIntoApp: copy,
      );

  test('in place (desktop): records the book at its own path', () async {
    final engine = FakeReaderEngine();
    final path = '$_fixtures/pride-and-prejudice.epub';
    final book = await opener(engine, copy: false).openFile(path);
    expect(book.title, 'Fake Book');
    expect(book.format, BookFormat.epub);
    expect(await db.books.localPath(book.id), path);
    expect(engine.opened, [path]);

    final again = await opener(engine, copy: false).openFile(path);
    expect(again.id, book.id);
  });

  test(
    'copied (Android): the book lives in app storage under its hash',
    () async {
      final engine = FakeReaderEngine();
      final book = await opener(
        engine,
        copy: true,
      ).openFile('$_fixtures/story.fb2');
      final stored = (await db.books.localPath(book.id))!;
      expect(stored, endsWith('${book.partialHash}.fb2'));
      expect(
        File(stored).lengthSync(),
        File('$_fixtures/story.fb2').lengthSync(),
      );
      expect(engine.opened, [stored]);
    },
  );

  test('the hash is the domain partial hash of the file', () async {
    final bytes = File('$_fixtures/story.fb2').readAsBytesSync();
    final placed = hashAndPlace('$_fixtures/story.fb2', dir.path, copy: false);
    final chunk = bytes.length < partialHashChunkBytes
        ? bytes.length
        : partialHashChunkBytes;
    expect(
      placed.hash,
      partialHash(
        size: bytes.length,
        head: bytes.sublist(0, chunk),
        tail: bytes.sublist(bytes.length - chunk),
      ),
    );
  });

  test('TXT is refused and not recorded', () async {
    final engine = FakeReaderEngine(
      make: (_) => FakeBookDocument(format: BookFormat.txt),
    );
    await expectLater(
      opener(engine, copy: false).openFile('$_fixtures/story.fb2'),
      throwsA(isA<UnsupportedFormatException>()),
    );
    expect(await db.books.watchRecent().first, isEmpty);
  });
}
