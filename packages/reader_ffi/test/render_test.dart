// Tile and cover rendering against libreader's test build, whose live counters catch leaked pixel
// buffers and jobs. Builds it on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';
import 'package:reader_ffi/src/root_ffi.dart';

import 'support/host_libreader.dart';
import 'support/native_counts.dart';

const _phone = LayoutParams(
  pageWidthPt: 360,
  pageHeightPt: 640,
  fontSizePt: 12,
);
const _none = (pixelBuffers: 0, jobs: 0, docs: 0, textBuffers: 0);
TileRequest _tile({
  int page = 0,
  double scale = 1,
  int x = 0,
  int y = 0,
  int w = 64,
  int h = 64,
  int background = 0xFFFFFFFF,
}) => TileRequest(
  page: page,
  scale: scale,
  x: x,
  y: y,
  w: w,
  h: h,
  invertText: false,
  backgroundRgba: background,
);

Matcher _readerError(ReaderError e) =>
    throwsA(isA<ReaderException>().having((x) => x.error, 'error', e));

void main() {
  late ReaderEngine engine;
  late NativeCounter counts;

  String fixture(String name) => '${fixturesDir.path}/$name';

  // Closed after the test even if it fails, so a failure doesn't leak into the next test's counts.
  Future<BookDocument> open(String name) async {
    final doc = await engine.open(fixture(name));
    addTearDown(doc.close);
    return doc;
  }

  setUpAll(() async {
    final dll = await buildHostLibreader(counting: true);
    debugRootFfiBudget = hostTestRootFfiBudget;
    debugLibreaderPath = dll;
    counts = NativeCounter(dll);
    engine = await ReaderEngine.start(workerThreads: 2);
  });

  tearDownAll(() => engine.dispose());

  // Every test leaves libreader holding nothing: no pixel buffer, job or document.
  tearDown(() async => expect(await counts.settle(_none), _none));

  test(
    'a tile of every openable fixture renders and releases its pixels',
    () async {
      final files =
          (jsonDecode(File(fixture('expected.json')).readAsStringSync())
                  as Map<String, Object?>)['files']!
              as Map<String, Object?>;
      for (final MapEntry(key: name, value: spec) in files.entries) {
        final e = spec! as Map<String, Object?>;
        if (e['corrupt'] == true || e.containsKey('password')) continue;
        final doc = await open(name);
        await doc.layout(_phone);
        final image = await doc.renderTile(_tile(w: 120, h: 90)).image;
        expect((image.width, image.height), (120, 90), reason: name);
        image.dispose();
        await doc.close();
      }
    },
  );

  test(
    'tile pixels are premultiplied RGBA over the requested background',
    () async {
      final doc = await open('text-outline.pdf');
      // Top-left corner of the page is margin: only the background shows. Half-transparent red.
      final image = await doc
          .renderTile(_tile(w: 8, h: 8, background: 0xFF000080))
          .image;
      final straight = (await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      ))!;
      image.dispose();
      await doc.close();
      final px = [for (var i = 0; i < 4; i++) straight.getUint8(i)];
      expect(px[0], closeTo(255, 2));
      expect(px[1], 0);
      expect(px[2], 0);
      expect(px[3], closeTo(128, 1));
    },
  );

  test(
    'a page outside the layout fails with range, and nothing is queued',
    () async {
      final doc = await open('comic.cbz');
      await expectLater(
        doc.renderTile(_tile(page: 5)).image,
        _readerError(ReaderError.range),
      );
      await doc.close();
    },
  );

  test(
    'cancel storm: every handle settles, cancelled ones as cancelled',
    () async {
      final doc = await open('pride-and-prejudice.epub');
      final pages = await doc.layout(_phone);
      final handles = [
        for (var i = 0; i < 300; i++)
          doc.renderTile(
            _tile(page: i % pages, scale: 3, w: 512, h: 512, y: (i % 3) * 256),
          ),
      ];
      // A third cancelled at once, a third once some results are back, the rest left to finish.
      for (var i = 0; i < handles.length; i += 3) {
        handles[i].cancel();
      }
      await handles[2].image.then((_) {}, onError: (Object _) {});
      for (var i = 1; i < handles.length; i += 3) {
        handles[i].cancel();
      }
      var images = 0;
      var cancelled = 0;
      for (final (i, h) in handles.indexed) {
        try {
          (await h.image).dispose();
          images++;
          expect(i % 3, isNot(0), reason: 'cancelled before any result: $i');
        } on ReaderException catch (e) {
          expect(e.error, ReaderError.cancelled);
          expect(i % 3, isNot(2), reason: 'never cancelled, yet failed: $i');
          cancelled++;
        }
        h.cancel(); // after completion: a no-op
      }
      expect(images + cancelled, handles.length);
      expect(cancelled, greaterThanOrEqualTo(100));
      expect(images, greaterThanOrEqualTo(100));
      await doc.close();
    },
  );

  test('close cancels the document\'s tiles in flight', () async {
    final doc = await open('text-outline.pdf');
    final handles = [
      for (var i = 0; i < 40; i++)
        doc.renderTile(_tile(page: i % 3, scale: 2, w: 512, h: 512)),
    ];
    await doc.close();
    for (final h in handles) {
      await expectLater(h.image, _readerError(ReaderError.cancelled));
    }
    expect(() => doc.renderTile(_tile()), throwsStateError);
  });

  test(
    'layout cancels older tiles; tiles requested during it see the new layout',
    () async {
      final doc = await open('alice-in-wonderland.epub');
      final big = await doc.layout(
        const LayoutParams(
          pageWidthPt: 720,
          pageHeightPt: 1280,
          fontSizePt: 12,
        ),
      );
      final old = doc.renderTile(_tile(scale: 2, w: 512, h: 512));
      final relayout = doc.layout(_phone); // more, smaller pages
      // Page `big` exists only in the new layout.
      final fresh = doc.renderTile(_tile(page: big));
      await expectLater(old.image, _readerError(ReaderError.cancelled));
      expect(await relayout, greaterThan(big));
      final image = await fresh.image;
      expect(image.width, 64);
      image.dispose();
      await doc.close();
    },
  );

  test('layout of a fixed-layout book keeps its tiles in flight', () async {
    final doc = await open('text-outline.pdf');
    final tile = doc.renderTile(_tile(scale: 2, w: 512, h: 512));
    await doc.layout(_phone); // a no-op for PDF: nothing to re-render
    final image = await tile.image;
    expect(image.width, 512);
    image.dispose();
  });

  test('after close, renderTile and cover throw synchronously', () async {
    final doc = await open('comic.cbz');
    await doc.close();
    expect(() => doc.renderTile(_tile()), throwsStateError);
    expect(() {
      doc.cover(); // a failed Future would not throw here
    }, throwsStateError);
  });

  test('engine dispose with tiles in flight releases everything', () async {
    final other = await ReaderEngine.start();
    addTearDown(other.dispose);
    final doc = await other.open(fixture('scanned.pdf'));
    final handles = [
      for (var i = 0; i < 30; i++)
        doc.renderTile(_tile(scale: 2, w: 512, h: 512, y: i * 16)),
    ];
    await other.dispose();
    for (final h in handles) {
      await expectLater(h.image, _readerError(ReaderError.cancelled));
    }
  });

  test('tile pixels are freed off the calling isolate; its root calls report to the engine zone', () async {
    // Freeing a multi-megabyte tile can take over a millisecond, so it happens on the pixel freer's isolate:
    // with every root call counted as slow, lr_free_pixels never shows up, while lr_render_tile_async (made
    // in the engine's zone) does.
    final reports = <String>[];
    final done = Completer<void>();
    runZonedGuarded(
      () async {
        final other = await ReaderEngine.start();
        addTearDown(other.dispose); // idempotent; disposes it if the body fails
        final doc = await other.open(fixture('comic.cbz'));
        debugRootFfiBudget = const Duration(microseconds: -1); // all slow
        try {
          (await doc.renderTile(_tile()).image).dispose();
        } finally {
          debugRootFfiBudget = hostTestRootFfiBudget;
        }
        await other.dispose();
        done.complete();
      },
      (e, s) {
        // Budget reports are collected; anything else (incl. a failed expect) fails the test, not hangs it.
        final message = e is AssertionError ? '${e.message}' : '';
        if (message.startsWith('reader_ffi: ')) {
          reports.add(message);
        } else if (!done.isCompleted) {
          done.completeError(e, s);
        }
      },
    );
    await done.future;
    expect(reports, contains(contains('lr_render_tile_async')));
    expect(reports, isNot(contains(contains('lr_free_pixels'))));
  });

  test(
    'a tile cancelled while it waits for a layout settles as cancelled',
    () async {
      final doc = await open('alice-in-wonderland.epub');
      final relayout = doc.layout(_phone);
      final waiting = doc.renderTile(_tile());
      waiting.cancel();
      await expectLater(waiting.image, _readerError(ReaderError.cancelled));
      await relayout;
      await doc.close();
    },
  );

  test('cover fits the box, keeps the page aspect and is opaque', () async {
    final doc = await open('text-outline.pdf'); // 612 x 792 pt
    final cover = (await doc.cover(maxW: 200, maxH: 300))!;
    await doc.close();
    expect((cover.width, cover.height), (200, 259));
    expect(cover.pixels, hasLength(200 * 259 * 4));
    for (var i = 3; i < cover.pixels.length; i += 4 * 97) {
      expect(cover.pixels[i], 255);
    }
    expect(
      cover.pixels.toSet(),
      hasLength(greaterThan(2)),
      reason: 'not blank',
    );
  });

  test('cover of a reflowable book uses the default box', () async {
    final doc = await open('pride-and-prejudice.epub');
    final cover = (await doc.cover())!;
    await doc.close();
    expect(cover.width, lessThanOrEqualTo(600));
    expect(cover.height, lessThanOrEqualTo(900));
    expect(cover.width == 600 || cover.height == 900, isTrue, reason: '$cover');
    // Its page 0 is blank in MuPDF's layout: the cover is the first page that is not.
    var inked = 0;
    for (var i = 0; i < cover.pixels.length; i += 4) {
      if (cover.pixels[i] < 200) inked++;
    }
    expect(inked, greaterThan(0), reason: 'not blank');
  });

  test('cover with a bad box throws argument', () async {
    final doc = await open('comic.cbz');
    await expectLater(doc.cover(maxW: 0), _readerError(ReaderError.argument));
    await expectLater(
      doc.cover(maxH: 8193),
      _readerError(ReaderError.argument),
    );
    expect((await doc.cover(maxW: 8192, maxH: 1))!.height, 1);
    await doc.close();
  });
}
