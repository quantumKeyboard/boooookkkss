import 'package:domain/domain.dart';

/// The book opened, but the reader does not support its format.
final class UnsupportedFormatException implements Exception {
  const UnsupportedFormatException(this.format);

  final BookFormat format;

  @override
  String toString() =>
      'UnsupportedFormatException: ${format.name} books are not supported';
}

/// Throws [UnsupportedFormatException] for formats the reader refuses.
///
/// TXT is dropped (ADR 0011): its chapter text takes seconds per chapter to compute.
void refuseUnsupported(DocInfo info) {
  if (info.format == BookFormat.txt) {
    throw UnsupportedFormatException(info.format);
  }
}
