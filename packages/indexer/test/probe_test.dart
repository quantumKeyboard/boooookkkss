// Builds libreader for the host on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'dart:io';

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:indexer/indexer.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';
import 'package:reader_ffi/src/root_ffi.dart';

import 'support/host_libreader.dart';

void main() {
  late ReaderEngine engine;
  late Directory covers;

  String fixture(String name) => '${fixturesDir.path}/$name';

  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    debugRootFfiBudget = hostTestRootFfiBudget;
    engine = await ReaderEngine.start(workerThreads: 2);
    covers = Directory.systemTemp.createTempSync('bk_covers');
  });

  tearDownAll(() async {
    await engine.dispose();
    covers.deleteSync(recursive: true);
  });

  Future<ProbedBook> probe(String name) => probeBook(
    engine: engine,
    path: fixture(name),
    partialHash: 'hash-$name',
    coversDir: covers.path,
  );

  for (final (name, format) in [
    ('pride-and-prejudice.epub', BookFormat.epub),
    ('alice-in-wonderland.epub', BookFormat.epub),
    ('alice-in-wonderland.mobi', BookFormat.mobi),
    ('story.fb2', BookFormat.fb2),
    ('text-outline.pdf', BookFormat.pdf),
    ('scanned.pdf', BookFormat.pdf),
    ('comic.cbz', BookFormat.cbz),
  ]) {
    test('$name: metadata, cover file and colour', () async {
      final book = await probe(name);
      expect(book.format, format);
      expect(book.title, isNotEmpty);
      expect(book.coverPath, 'hash-$name.jpg');
      final file = File('${covers.path}/${book.coverPath}');
      expect(file.existsSync(), isTrue);
      final jpg = img.decodeJpg(file.readAsBytesSync())!;
      expect(jpg.width, lessThanOrEqualTo(400));
      expect(jpg.height, lessThanOrEqualTo(600));
      expect(jpg.width == 400 || jpg.height == 600, isTrue);
    });
  }

  test('title falls back to the file name; has_text_layer is real', () async {
    final scanned = await probe('scanned.pdf');
    expect(scanned.hasTextLayer, isFalse);
    final text = await probe('text-outline.pdf');
    expect(text.hasTextLayer, isTrue);
    expect(titleFromPath('/a/b/My Book.v2.EPUB'), 'My Book.v2');
    expect(titleFromPath(r'C:\x\.hidden'), '.hidden');
  });

  test('a coloured cover has a dominant colour', () async {
    final book = await probe('comic.cbz');
    expect(book.dominantColor, isNotNull);
    expect(book.dominantColor! >> 24, 0xFF);
  });

  test('corrupt and encrypted files are typed failures', () async {
    await expectLater(
      probe('corrupt.epub'),
      throwsA(
        isA<ProbeFailure>().having(
          (e) => e.kind,
          'kind',
          ProbeFailureKind.corrupt,
        ),
      ),
    );
    await expectLater(
      probe('password.pdf'),
      throwsA(
        isA<ProbeFailure>().having(
          (e) => e.kind,
          'kind',
          ProbeFailureKind.password,
        ),
      ),
    );
  });

  test('hashFile equals the domain partial hash', () async {
    final path = fixture('pride-and-prejudice.epub');
    final f = File(path);
    final bytes = f.readAsBytesSync();
    final chunk = 64 * 1024;
    final expected = partialHash(
      size: bytes.length,
      head: bytes.sublist(0, chunk),
      tail: bytes.sublist(bytes.length - chunk),
    );
    final r = await hashFile(path);
    expect(r.hash, expected);
    expect(r.size, bytes.length);
    // Tiny files: head and tail are the whole file.
    final tiny = File('${covers.path}/tiny.bin')..writeAsBytesSync([1, 2, 3]);
    expect((await hashFile(tiny.path)).size, 3);
  });
}
