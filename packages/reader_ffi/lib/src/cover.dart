import 'dart:typed_data';

/// A small, opaque thumbnail of a book's first page, as raw pixels (for WebP encoding and colour
/// quantisation; not a `ui.Image`, so it can be made and used off the UI isolate).
final class CoverImage {
  const CoverImage({
    required this.width,
    required this.height,
    required this.pixels,
  });

  final int width;
  final int height;

  /// RGBA8888, alpha always 255, rows of `width * 4` bytes, top row first.
  final Uint8List pixels;

  @override
  String toString() => 'CoverImage($width x $height)';
}
