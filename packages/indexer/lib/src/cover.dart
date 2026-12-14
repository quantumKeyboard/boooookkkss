import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:reader_ffi/reader_ffi.dart';

/// JPEG bytes of [cover] (opaque RGBA in, quality 0–100). Run it on a background isolate.
Uint8List encodeCoverJpeg(CoverImage cover, {int quality = 85}) {
  final image = img.Image.fromBytes(
    width: cover.width,
    height: cover.height,
    bytes: cover.pixels.buffer,
    bytesOffset: cover.pixels.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return img.encodeJpg(image, quality: quality);
}

/// The cover's main colour as ARGB: pixels are quantised to 16 colours (median cut on a 4-bit-per-channel
/// histogram) and the most populous one that is not near-black (luma < 24) or near-white (luma > 232) wins.
/// Null when every colour is near-black or near-white. Run it on a background isolate.
int? dominantColorOf(CoverImage cover) {
  final px = cover.pixels;
  final hist = List<int>.filled(4096, 0);
  final total = cover.width * cover.height;
  final step = total > 40000 ? 4 : 1; // sampling is plenty for a thumbnail
  for (var i = 0; i < total; i += step) {
    final o = i * 4;
    hist[((px[o] >> 4) << 8) | ((px[o + 1] >> 4) << 4) | (px[o + 2] >> 4)]++;
  }
  final buckets = <_Bucket>[
    for (var k = 0; k < 4096; k++)
      if (hist[k] > 0) _Bucket(k >> 8, (k >> 4) & 15, k & 15, hist[k]),
  ];
  if (buckets.isEmpty) return null;

  final boxes = <_Box>[_Box(buckets)];
  while (boxes.length < 16) {
    boxes.sort((a, b) => b.count.compareTo(a.count));
    final splittable = boxes.where((b) => b.items.length > 1).toList();
    if (splittable.isEmpty) break;
    final box = splittable.first;
    boxes.remove(box);
    boxes.addAll(box.split());
  }

  boxes.sort((a, b) => b.count.compareTo(a.count));
  for (final box in boxes) {
    final (r, g, b) = box.average();
    final luma = (299 * r + 587 * g + 114 * b) ~/ 1000;
    if (luma < 24 || luma > 232) continue;
    return 0xFF000000 | (r << 16) | (g << 8) | b;
  }
  return null;
}

final class _Bucket {
  _Bucket(this.r, this.g, this.b, this.n);

  final int r, g, b, n; // 4-bit channels
  int channel(int c) => c == 0 ? r : (c == 1 ? g : b);
}

final class _Box {
  _Box(this.items) {
    count = items.fold(0, (s, b) => s + b.n);
  }

  final List<_Bucket> items;
  late final int count;

  List<_Box> split() {
    var bestChannel = 0, bestRange = -1;
    for (var c = 0; c < 3; c++) {
      var lo = 15, hi = 0;
      for (final b in items) {
        final v = b.channel(c);
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
      if (hi - lo > bestRange) {
        bestRange = hi - lo;
        bestChannel = c;
      }
    }
    final sorted = [
      ...items,
    ]..sort((a, b) => a.channel(bestChannel).compareTo(b.channel(bestChannel)));
    var acc = 0, cut = 1;
    for (var i = 0; i < sorted.length - 1; i++) {
      acc += sorted[i].n;
      cut = i + 1;
      if (acc * 2 >= count) break;
    }
    return [_Box(sorted.sublist(0, cut)), _Box(sorted.sublist(cut))];
  }

  /// The population-weighted mean colour, 8-bit channels (4-bit values scaled up, bucket centre).
  (int, int, int) average() {
    var r = 0, g = 0, b = 0;
    for (final i in items) {
      r += i.r * i.n;
      g += i.g * i.n;
      b += i.b * i.n;
    }
    int ch(int sum) => ((sum / count) * 16 + 8).round().clamp(0, 255);
    return (ch(r), ch(g), ch(b));
  }
}
