import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:indexer/indexer.dart';

void main() {
  late Directory root;

  void touch(String rel, [int bytes = 3]) {
    final f = File('${root.path}/$rel')..createSync(recursive: true);
    f.writeAsBytesSync(List.filled(bytes, 1));
  }

  setUp(() => root = Directory.systemTemp.createTempSync('bk_scan'));
  tearDown(() => root.deleteSync(recursive: true));

  test('finds supported files at any depth with their shelf paths', () async {
    touch('top.epub');
    touch('Fiction/a.pdf');
    touch('Fiction/Classics/b.mobi');
    touch('A/B/C/D/deep.fb2', 10);
    touch('x.xps');
    touch('y.cbz');
    final scan = await scanFolder(root.path);
    final byName = {
      for (final f in scan.files) f.path.split(RegExp(r'[/\\]')).last: f,
    };
    expect(byName.keys.toSet(), {
      'top.epub',
      'a.pdf',
      'b.mobi',
      'deep.fb2',
      'x.xps',
      'y.cbz',
    });
    expect(byName['top.epub']!.shelfPath, '');
    expect(byName['a.pdf']!.shelfPath, 'Fiction');
    expect(byName['b.mobi']!.shelfPath, 'Fiction/Classics');
    expect(byName['deep.fb2']!.shelfPath, 'A/B/C/D');
    expect(byName['deep.fb2']!.sizeBytes, 10);
    expect(byName['deep.fb2']!.mtimeMs, greaterThan(0));
    expect(scan.errors, isEmpty);
  });

  test('extensions are case-insensitive; TXT and others are ignored', () async {
    touch('Loud.EPUB');
    touch('Mixed.Pdf');
    touch('notes.txt');
    touch('cover.jpg');
    touch('archive.epub.bak');
    touch('noext');
    final scan = await scanFolder(root.path);
    expect(scan.files.map((f) => f.path.split(RegExp(r'[/\\]')).last), [
      'Loud.EPUB',
      'Mixed.Pdf',
    ]);
  });

  test('hidden and dollar folders are not walked', () async {
    touch('.hidden/a.epub');
    touch(r'$RECYCLE.BIN/b.epub');
    touch('ok/c.epub');
    final scan = await scanFolder(root.path);
    expect(scan.files.map((f) => f.shelfPath), ['ok']);
  });

  test('a missing root is an error, not a throw', () async {
    final scan = await scanFolder('${root.path}/nope');
    expect(scan.files, isEmpty);
    expect(scan.errors.single.message, contains('not found'));
  });

  test(
    'a trailing separator on the root does not change shelf paths',
    () async {
      touch('S/a.epub');
      final scan = await scanFolder('${root.path}/');
      expect(scan.files.single.shelfPath, 'S');
    },
  );

  test('isSupportedBookFile', () {
    expect(isSupportedBookFile('/a/b/c.EPUB'), isTrue);
    expect(isSupportedBookFile(r'C:\a\b.cbz'), isTrue);
    expect(isSupportedBookFile('/a.b/c'), isFalse);
    expect(isSupportedBookFile('/a/.epub'), isFalse);
    expect(isSupportedBookFile('/a/notes.txt'), isFalse);
  });
}
