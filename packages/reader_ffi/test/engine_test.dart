// Builds libreader for the host on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';
import 'package:reader_ffi/src/root_ffi.dart';

import 'support/host_libreader.dart';

const _formats = {
  'pdf': BookFormat.pdf,
  'epub': BookFormat.epub,
  'mobi': BookFormat.mobi,
  'fb2': BookFormat.fb2,
  'cbz': BookFormat.cbz,
};

const _phone = LayoutParams(
  pageWidthPt: 360,
  pageHeightPt: 640,
  fontSizePt: 12,
);

void main() {
  late ReaderEngine engine;
  final expected =
      (jsonDecode(File('${fixturesDir.path}/expected.json').readAsStringSync())
              as Map<String, Object?>)['files']!
          as Map<String, Object?>;

  String fixture(String name) => '${fixturesDir.path}/$name';

  setUpAll(() async {
    debugLibreaderPath = await buildHostLibreader();
    debugRootFfiBudget = hostTestRootFfiBudget;
    engine = await ReaderEngine.start(workerThreads: 2);
  });

  tearDownAll(() => engine.dispose());

  test('expected.json lists the fixtures', () {
    expect(expected.keys, hasLength(greaterThanOrEqualTo(9)));
  });

  group('every fixture matches expected.json', () {
    for (final MapEntry(key: name, value: spec) in expected.entries) {
      final e = spec! as Map<String, Object?>;
      test(name, () async {
        if (e['corrupt'] == true) {
          await expectLater(
            engine.open(fixture(name)),
            throwsA(
              isA<ReaderException>()
                  .having((x) => x.error, 'error', ReaderError.open)
                  .having((x) => x.message, 'message', isNotEmpty),
            ),
          );
          return;
        }
        if (e.containsKey('password')) {
          await expectLater(
            engine.open(fixture(name)),
            throwsA(
              isA<ReaderException>().having(
                (x) => x.error,
                'error',
                ReaderError.password,
              ),
            ),
          );
          return;
        }

        final doc = await engine.open(fixture(name));
        try {
          final info = doc.info;
          expect(info.format, _formats[e['format']], reason: '$info');
          if (e['has_text_layer'] case final bool hasText) {
            expect(info.hasTextLayer, hasText, reason: '$info');
          }
          // Fixtures with a fixed page count are the fixed-layout ones (PDF, CBZ); the rest reflow.
          expect(info.reflowable, !e.containsKey('pages'), reason: '$info');
          if (e['pages'] case final int pages) {
            expect(info.pageCount, pages);
            expect(info.chapterCount, pages);
          }
          if (info.reflowable) {
            // Proposal 317: no layout until the app asks for one.
            expect(info.pageCount, 0, reason: '$info');
            expect(info.chapterCount, 0, reason: '$info');
          } else {
            expect(info.chapterCount, greaterThan(0));
          }

          final count = await doc.layout(_phone);
          expect(count, greaterThan(0));
          expect(doc.info.chapterCount, greaterThan(0));
          expect(doc.info.pageCount, count, reason: 'info follows layout');

          final last = count - 1;
          for (final page in {0, last}) {
            final loc = await doc.pageToLocation(page);
            expect(loc.chapter, inInclusiveRange(0, doc.info.chapterCount - 1));
            expect(await doc.locationToPage(loc), page);
            final size = await doc.pageSize(page);
            expect(size.width, greaterThan(0));
            expect(size.height, greaterThan(0));
            if (info.reflowable) {
              expect(size.width, closeTo(_phone.pageWidthPt, 0.5));
              expect(size.height, closeTo(_phone.pageHeightPt, 0.5));
            } else if (name == 'text-outline.pdf') {
              // US Letter MediaBox (tool/make_fixtures.py); layout must not change it.
              expect(size.width, closeTo(612, 0.5));
              expect(size.height, closeTo(792, 0.5));
            }
          }
          // A tile of page 0, smaller than the page so the rect matters (F-ENG-03).
          final tile = doc.renderTile(
            const TileRequest(
              page: 0,
              scale: 1.5,
              x: 10,
              y: 20,
              w: 300,
              h: 200,
              invertText: false,
              backgroundRgba: 0xFFFFFFFF,
            ),
          );
          final image = await tile.image;
          expect((image.width, image.height), (300, 200));
          image.dispose();

          await expectLater(
            doc.pageToLocation(count),
            throwsA(
              isA<ReaderException>().having(
                (x) => x.error,
                'error',
                ReaderError.range,
              ),
            ),
          );
        } finally {
          await doc.close();
        }
      });
    }
  });

  test('reflowable layout depends on the page box', () async {
    final doc = await engine.open(fixture('pride-and-prejudice.epub'));
    addTearDown(doc.close);
    expect(doc.info.reflowable, isTrue);
    final small = await doc.layout(_phone);
    final big = await doc.layout(
      const LayoutParams(pageWidthPt: 720, pageHeightPt: 1280, fontSizePt: 12),
    );
    expect(big, lessThan(small));
    expect(doc.info.pageCount, big);
    final css = await doc.layout(
      const LayoutParams(
        pageWidthPt: 360,
        pageHeightPt: 640,
        fontSizePt: 12,
        userCss: 'body { line-height: 3 !important; }',
      ),
    );
    expect(css, greaterThan(small), reason: 'user CSS reaches the layout');
  });

  test('epub metadata comes through as strings', () async {
    final doc = await engine.open(fixture('pride-and-prejudice.epub'));
    addTearDown(doc.close);
    expect(doc.info.title, contains('Pride'));
    expect(doc.info.author, contains('Austen'));
  });

  test('missing file throws ReaderException(open)', () async {
    await expectLater(
      engine.open(fixture('no-such-book.epub')),
      throwsA(
        isA<ReaderException>()
            .having((x) => x.error, 'error', ReaderError.open)
            .having((x) => x.message, 'message', isNotEmpty),
      ),
    );
  });

  test('non-ASCII paths open', () async {
    final dir = Directory.systemTemp.createTempSync('reader_ffi_é');
    addTearDown(() => dir.deleteSync(recursive: true));
    final copy = File(fixture('story.fb2'))
        .copySync('${dir.path}/историйка ✓.fb2');
    final doc = await engine.open(copy.path);
    expect(doc.info.format, BookFormat.fb2);
    await doc.close();
  });

  test('calls queued before close still complete; later calls throw', () async {
    final doc = await engine.open(fixture('alice-in-wonderland.epub'));
    final layout = doc.layout(_phone);
    final loc = doc.pageToLocation(0);
    final closed = doc.close();
    expect(await layout, greaterThan(0));
    expect(await loc, const Location(chapter: 0, pageInChapter: 0));
    await closed;
    await doc.close(); // idempotent
    // Synchronously, as BookDocument documents (a failed Future would not throw inside these blocks).
    expect(() {
      doc.pageSize(0);
    }, throwsStateError);
    expect(() {
      doc.layout(_phone);
    }, throwsStateError);
    expect(() {
      doc.pageToLocation(0);
    }, throwsStateError);
    expect(() {
      doc.locationToPage(const Location(chapter: 0, pageInChapter: 0));
    }, throwsStateError);
  });

  test('several documents stay independent', () async {
    final a = await engine.open(fixture('text-outline.pdf'));
    final b = await engine.open(fixture('comic.cbz'));
    addTearDown(a.close);
    addTearDown(b.close);
    expect(a.info.pageCount, 3);
    expect(b.info.pageCount, 5);
    await a.close();
    expect((await b.pageSize(4)).width, greaterThan(0));
  });

  test('dispose closes open documents and refuses new work', () async {
    final other = await ReaderEngine.start();
    final doc = await other.open(fixture('story.fb2'));
    final ownDoc = await engine.open(fixture('story.fb2'));
    addTearDown(ownDoc.close);
    await ownDoc.layout(_phone);
    await other.dispose();
    expect(() => doc.pageSize(0), throwsStateError);
    expect(() => other.open(fixture('story.fb2')), throwsStateError);
    await other.dispose(); // idempotent

    // libreader is process-wide: disposing one engine must not shut it down under another.
    expect((await ownDoc.pageSize(0)).width, greaterThan(0));
    final again = await engine.open(fixture('text-outline.pdf'));
    expect(again.info.pageCount, 3);
    await again.close();
  });

  test('engines started and disposed concurrently keep libreader up', () async {
    final engines = await Future.wait([
      for (var i = 0; i < 3; i++) ReaderEngine.start(),
    ]);
    await Future.wait([for (final e in engines) e.dispose()]);
    final doc = await engine.open(fixture('comic.cbz'));
    expect(doc.info.pageCount, 5);
    await doc.close();
  });

  test('libreader calls on the calling isolate are held to 1 ms', () {
    debugRootFfiBudget = rootFfiBudget; // the suite runs with a looser one
    addTearDown(() => debugRootFfiBudget = hostTestRootFfiBudget);
    rootFfiCall('warm-up', (b) => b.lr_last_error()); // symbol lookup is lazy
    // A real, non-blocking call passes …
    final msg = rootFfiCall('lr_last_error', (b) => b.lr_last_error());
    expect(msg.address, isNot(0));
    // … one that blocks is reported (and would fail the test outside this guarded zone).
    final errors = <Object>[];
    runZonedGuarded(
      () => rootFfiCall('slow', (b) {
        b.lr_last_error();
        sleep(const Duration(milliseconds: 5));
      }),
      (e, _) => errors.add(e),
    );
    expect(errors, [isA<AssertionError>()]);
  });

  test('bad start arguments throw ReaderException(argument)', () async {
    await expectLater(
      ReaderEngine.start(workerThreads: -1),
      throwsA(
        isA<ReaderException>().having(
          (x) => x.error,
          'error',
          ReaderError.argument,
        ),
      ),
    );
  });
}
