import 'dart:math';
import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

Anchor a(int chapter, int offset) =>
    Anchor(bookId: 'b', chapter: chapter, offset: offset);

void main() {
  final l = ChapterLengths([100, 0, 250, 40]);

  test('totals and charsBefore', () {
    expect(l.chapterCount, 4);
    expect(l.total, 390);
    expect(l.charsBefore(a(0, 0)), 0);
    expect(l.charsBefore(a(0, 70)), 70);
    expect(l.charsBefore(a(1, 0)), 100);
    expect(l.charsBefore(a(2, 10)), 110);
    expect(l.charsBefore(a(3, 40)), 390);
  });

  test('offsets clamp into the chapter, odd chapters are safe', () {
    expect(l.charsBefore(a(0, 5000)), 100);
    expect(l.charsBefore(a(0, -5)), 0);
    expect(l.charsBefore(a(-1, 3)), 0);
    expect(l.charsBefore(a(4, 0)), 390);
    expect(l.charsBefore(a(99, 99)), 390);
    expect(ChapterLengths(const []).charsBefore(a(0, 0)), 0);
  });

  test('charsBefore is monotonic in the anchor', () {
    final rnd = Random(3);
    final lens = ChapterLengths([
      for (var i = 0; i < 20; i++) rnd.nextInt(500),
    ]);
    final anchors = [
      for (var i = 0; i < 300; i++) a(rnd.nextInt(22), rnd.nextInt(600)),
    ]..sort();
    for (var i = 1; i < anchors.length; i++) {
      expect(
        lens.charsBefore(anchors[i]),
        greaterThanOrEqualTo(lens.charsBefore(anchors[i - 1])),
      );
    }
  });

  test('encode/decode round trip, including big numbers and empty', () {
    for (final x in [
      l,
      ChapterLengths(const []),
      ChapterLengths([0, 127, 128, 16383, 16384, 5000000]),
    ]) {
      expect(ChapterLengths.decode(x.encode()), x);
    }
    final rnd = Random(9);
    final big = ChapterLengths([
      for (var i = 0; i < 3000; i++) rnd.nextInt(90000),
    ]);
    expect(ChapterLengths.decode(big.encode()), big);
  });

  test('decode rejects corrupt input', () {
    final good = l.encode();
    expect(() => ChapterLengths.decode(Uint8List(0)), throwsFormatException);
    expect(
      () => ChapterLengths.decode(Uint8List.fromList([2, 0])),
      throwsFormatException,
    );
    expect(
      () => ChapterLengths.decode(good.sublist(0, good.length - 1)),
      throwsFormatException,
    );
    expect(
      () => ChapterLengths.decode(Uint8List.fromList([...good, 0])),
      throwsFormatException,
    );
    expect(
      () => ChapterLengths.decode(Uint8List.fromList([1, 0xff, 0xff, 0xff])),
      throwsFormatException,
    );
  });

  test('negative lengths are refused', () {
    expect(() => ChapterLengths([1, -1]), throwsArgumentError);
  });
}
