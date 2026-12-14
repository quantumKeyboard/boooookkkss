import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:indexer/src/cover.dart';
import 'package:reader_ffi/reader_ffi.dart';

CoverImage _paint(
  int w,
  int h,
  int Function(int x, int y) color, // 0xRRGGBB
) {
  final px = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = color(x, y);
      final o = (y * w + x) * 4;
      px[o] = (c >> 16) & 255;
      px[o + 1] = (c >> 8) & 255;
      px[o + 2] = c & 255;
      px[o + 3] = 255;
    }
  }
  return CoverImage(width: w, height: h, pixels: px);
}

int _r(int argb) => (argb >> 16) & 255;
int _g(int argb) => (argb >> 8) & 255;
int _b(int argb) => argb & 255;

void main() {
  group('dominantColorOf', () {
    test('a flat colour is that colour (within a bucket)', () {
      final c = dominantColorOf(_paint(80, 120, (x, y) => 0x2060C0))!;
      expect(c >> 24, 0xFF);
      expect(_r(c), closeTo(0x20, 8));
      expect(_g(c), closeTo(0x60, 8));
      expect(_b(c), closeTo(0xC0, 8));
    });

    test('a mostly black cover with a teal band is teal', () {
      final c = dominantColorOf(
        _paint(80, 120, (x, y) => y > 90 ? 0x14B8A6 : 0x050505),
      )!;
      expect(_g(c), greaterThan(_r(c) + 60));
      expect(_b(c), greaterThan(_r(c) + 60));
    });

    test('a white page with a coloured band is the band', () {
      final c = dominantColorOf(
        _paint(80, 120, (x, y) => y < 40 ? 0xC03020 : 0xFAFAFA),
      )!;
      expect(_r(c), greaterThan(_g(c) + 80));
    });

    test('the most populous non-extreme colour wins', () {
      final c = dominantColorOf(
        _paint(
          100,
          100,
          (x, y) => x < 20 ? 0x2040A0 : (x < 80 ? 0xA04020 : 0x000000),
        ),
      )!;
      expect(_r(c), greaterThan(_b(c)));
    });

    test('all white, all black and empty give null', () {
      expect(dominantColorOf(_paint(30, 30, (x, y) => 0xFFFFFF)), isNull);
      expect(dominantColorOf(_paint(30, 30, (x, y) => 0x000000)), isNull);
      expect(
        dominantColorOf(CoverImage(width: 0, height: 0, pixels: Uint8List(0))),
        isNull,
      );
    });

    test('a real-size cover is sampled and still right', () {
      final c = dominantColorOf(_paint(400, 600, (x, y) => 0x884400))!;
      expect(_r(c), closeTo(0x88, 10));
    });
  });

  test('encodeCoverJpeg round-trips size and colour', () {
    final jpg = encodeCoverJpeg(_paint(120, 180, (x, y) => 0x3366CC));
    expect(jpg.length, lessThan(120 * 180));
    final back = img.decodeJpg(jpg)!;
    expect(back.width, 120);
    expect(back.height, 180);
    final p = back.getPixel(60, 90);
    expect(p.r.toInt(), closeTo(0x33, 12));
    expect(p.b.toInt(), closeTo(0xCC, 12));
  });
}
