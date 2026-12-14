import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The key of the device-local layout cache: a lowercase sha256 hex of
/// everything that changes pagination, including the page (viewport) size
/// (ADR 0009, proposal 303).
///
/// Persisted, so the encoding is frozen: the ASCII tag `ls2`, then the
/// fields in parameter order, each string as a 4-byte unsigned big-endian
/// UTF-8 byte length followed by its UTF-8 bytes, each number as an 8-byte
/// big-endian IEEE-754 double (`-0.0` is written as `0.0`). Throws
/// [ArgumentError] for NaN or infinite numbers.
String layoutSignature({
  required String fontFamily,
  required double fontSize,
  required double width,
  required double height,
  required double lineSpacing,
  required double margins,
  required String themeCss,
}) {
  final out = BytesBuilder(copy: false)
    ..add(ascii.encode('ls2'))
    ..add(_string(fontFamily))
    ..add(_number(fontSize, 'fontSize'))
    ..add(_number(width, 'width'))
    ..add(_number(height, 'height'))
    ..add(_number(lineSpacing, 'lineSpacing'))
    ..add(_number(margins, 'margins'))
    ..add(_string(themeCss));
  return sha256.convert(out.takeBytes()).toString();
}

Uint8List _string(String s) {
  final bytes = utf8.encode(s);
  final out = ByteData(4 + bytes.length)..setUint32(0, bytes.length);
  final list = out.buffer.asUint8List()..setRange(4, 4 + bytes.length, bytes);
  return list;
}

Uint8List _number(double v, String name) {
  if (!v.isFinite) {
    throw ArgumentError.value(v, name, 'must be finite');
  }
  // `v + 0.0` turns -0.0 into 0.0 and leaves every other value unchanged.
  return (ByteData(8)..setFloat64(0, v + 0.0)).buffer.asUint8List();
}

/// How many bytes from each end of a file go into [partialHash] (64 KB).
const int partialHashChunkBytes = 64 * 1024;

/// A book's identity: `sha256(size ‖ head ‖ tail)` as lowercase hex.
///
/// This value names books on disk and in R2, so its byte layout is frozen:
/// - `size` is the file length in bytes, as an 8-byte unsigned big-endian
///   integer;
/// - [head] is the first `min(size, 64 KB)` bytes of the file;
/// - [tail] is the last `min(size, 64 KB)` bytes of the file.
///
/// For files shorter than 128 KB, [head] and [tail] overlap; for files of
/// 64 KB or less they are both the whole file. [head] and [tail] must hold raw
/// bytes (0..255); larger values are cut to their low 8 bits. Reading the
/// bytes is the caller's job (this package does no IO). Throws [ArgumentError] when [size]
/// is negative or a chunk has the wrong length.
String partialHash({
  required int size,
  required List<int> head,
  required List<int> tail,
}) {
  if (size < 0) {
    throw ArgumentError.value(size, 'size', 'must not be negative');
  }
  final chunk = size < partialHashChunkBytes ? size : partialHashChunkBytes;
  if (head.length != chunk) {
    throw ArgumentError.value(
      head.length,
      'head',
      'length must be min(size, $partialHashChunkBytes) = $chunk',
    );
  }
  if (tail.length != chunk) {
    throw ArgumentError.value(
      tail.length,
      'tail',
      'length must be min(size, $partialHashChunkBytes) = $chunk',
    );
  }
  final sizeBytes = ByteData(8)..setUint64(0, size);
  final input = BytesBuilder(copy: false)
    ..add(sizeBytes.buffer.asUint8List())
    ..add(head)
    ..add(tail);
  return sha256.convert(input.takeBytes()).toString();
}
