import 'dart:typed_data';

import 'anchor.dart';

/// Characters of chapter text per chapter (per page for fixed layout), the same in every layout, so
/// "how far into the book" is a plain sum (docs/modules/stats.md).
final class ChapterLengths {
  ChapterLengths(Iterable<int> lengths)
    : _lengths = List.unmodifiable(lengths),
      _before = _prefix(lengths) {
    if (_lengths.any((l) => l < 0)) {
      throw ArgumentError('A chapter length cannot be negative');
    }
  }

  static List<int> _prefix(Iterable<int> lengths) {
    final out = <int>[0];
    var sum = 0;
    for (final l in lengths) {
      sum += l < 0 ? 0 : l;
      out.add(sum);
    }
    return out;
  }

  final List<int> _lengths;
  final List<int> _before; // _before[i] = chars of chapters < i; last = total

  int get chapterCount => _lengths.length;
  int get total => _before.last;
  List<int> get lengths => _lengths;

  /// Chars of chapter text before [a]: earlier chapters plus the offset (clamped into its chapter). A chapter
  /// past the end counts the whole book; a negative one nothing.
  int charsBefore(Anchor a) {
    if (a.chapter < 0) return 0;
    if (a.chapter >= _lengths.length) return total;
    final off = a.offset < 0
        ? 0
        : (a.offset > _lengths[a.chapter] ? _lengths[a.chapter] : a.offset);
    return _before[a.chapter] + off;
  }

  /// Version 1: `[1, varint count, varint length...]`.
  Uint8List encode() {
    final b = BytesBuilder()..addByte(1);
    _varint(b, _lengths.length);
    for (final l in _lengths) {
      _varint(b, l);
    }
    return b.toBytes();
  }

  /// Throws [FormatException] on another version, truncation or trailing bytes.
  static ChapterLengths decode(Uint8List bytes) {
    if (bytes.isEmpty || bytes[0] != 1) {
      throw const FormatException('Unknown chapter lengths version');
    }
    var i = 1;
    int read() {
      var shift = 0, v = 0;
      while (true) {
        if (i >= bytes.length || shift > 49) {
          throw const FormatException('Truncated chapter lengths');
        }
        final byte = bytes[i++];
        v |= (byte & 0x7f) << shift;
        if (byte & 0x80 == 0) return v;
        shift += 7;
      }
    }

    final n = read();
    if (n > bytes.length) {
      throw const FormatException('Corrupt chapter lengths');
    }
    final out = [for (var k = 0; k < n; k++) read()];
    if (i != bytes.length) {
      throw const FormatException('Trailing bytes in chapter lengths');
    }
    return ChapterLengths(out);
  }

  @override
  bool operator ==(Object other) =>
      other is ChapterLengths &&
      other._lengths.length == _lengths.length &&
      Iterable<int>.generate(_lengths.length)
          .every((k) => _lengths[k] == other._lengths[k]);

  @override
  int get hashCode => Object.hashAll(_lengths);

  static void _varint(BytesBuilder b, int v) {
    while (v >= 0x80) {
      b.addByte((v & 0x7f) | 0x80);
      v >>= 7;
    }
    b.addByte(v);
  }
}
