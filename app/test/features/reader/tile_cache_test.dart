import 'dart:ui' as ui;

import 'package:boooookkkss/features/reader/page_tiles.dart';
import 'package:boooookkkss/features/reader/tile_cache.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

TileKey _key(int y) => (
  layout: 'sig',
  page: 0,
  scale: 1,
  y: y,
  h: 10,
  invertText: false,
  background: 0xFFFFFFFF,
);

Future<ui.Image> _image(int w, int h) => FakeTileHandle(w, h).image;

void main() {
  group('LruTileCache', () {
    test('never holds more than its cap; evicts least recently used', () async {
      final cache = LruTileCache(
        capBytes: 3 * 10 * 10 * 4,
      ); // three 10×10 tiles
      for (var i = 0; i < 3; i++) {
        cache.put(_key(i), await _image(10, 10));
      }
      cache.get(_key(0))?.dispose(); // 0 is now the most recently used
      for (var i = 3; i < 20; i++) {
        cache.put(_key(i), await _image(10, 10));
        expect(cache.bytes, lessThanOrEqualTo(cache.capBytes));
        if (i == 3) {
          expect(cache.get(_key(1)), isNull); // evicted first
          final zero = cache.get(_key(0));
          expect(zero, isNotNull);
          zero!.dispose();
        }
      }
      expect(cache.bytes, 3 * 400);
      cache.clear();
      expect(cache.bytes, 0);
      expect(cache.get(_key(19)), isNull);
    });

    test('a clone handed out survives eviction', () async {
      final cache = LruTileCache(capBytes: 400);
      cache.put(_key(0), await _image(10, 10));
      final clone = cache.get(_key(0))!;
      cache.put(_key(1), await _image(10, 10)); // evicts 0
      expect(clone.debugDisposed, isFalse);
      expect(clone.width, 10);
      clone.dispose();
      cache.clear();
    });

    test('a tile bigger than the cap is not kept', () async {
      final cache = LruTileCache(capBytes: 100);
      cache.put(_key(0), await _image(10, 10));
      expect(cache.bytes, 0);
    });

    test('caps: 100 MB Android, 150 MB desktop', () {
      expect(tileCacheCapBytes(TargetPlatform.android), 100 * 1024 * 1024);
      expect(tileCacheCapBytes(TargetPlatform.windows), 150 * 1024 * 1024);
    });
  });

  group('PageTiles', () {
    Widget host(FakeBookDocument doc, {double dpr = 1}) => MediaQuery(
      data: MediaQueryData(devicePixelRatio: dpr),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: PageTiles(
            doc: doc,
            layoutKey: 'sig',
            page: 2,
            pageWidthPt: 400,
            cropTop: 10,
            cropBottom: 500,
            scale: 1,
            background: const Color(0xFF000000),
            backgroundRgba: 0x000000FF,
          ),
        ),
      ),
    );

    testWidgets(
      'requests full-width tiles of at most 512 device px over the crop',
      (tester) async {
        final doc = FakeBookDocument();
        await tester.runAsync(() async {
          await tester.pumpWidget(ProviderScope(child: host(doc, dpr: 2)));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        expect(tester.getSize(find.byType(PageTiles)), const Size(400, 490));
        expect(doc.tiles.map((t) => (t.page, t.scale, t.x, t.y, t.w, t.h)), [
          (2, 2.0, 0, 20, 800, 512),
          (2, 2.0, 0, 532, 800, 468),
        ]);
      },
    );

    testWidgets('a second page view reuses cached tiles', (tester) async {
      final doc = FakeBookDocument();
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: host(doc)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          UncontrolledProviderScope(container: container, child: host(doc)),
        );
      });
      expect(doc.tiles, hasLength(1)); // 490 px: one tile, rendered once
      expect(container.read(tileCacheProvider).bytes, 400 * 490 * 4);
    });
  });
}
