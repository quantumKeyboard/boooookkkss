/// Why a libreader call failed (mirrors `lr_status`, minus `LR_OK`).
enum ReaderError {
  /// Bad argument (`LR_E_ARG`), including use before the library is initialised.
  argument,

  /// Cannot open the file, or the format is unsupported (`LR_E_OPEN`).
  open,

  /// The document is encrypted (`LR_E_PASSWORD`).
  password,

  /// Page, chapter or offset out of range (`LR_E_RANGE`).
  range,

  /// Rendering failed (`LR_E_RENDER`).
  render,

  /// The request was cancelled (`LR_E_CANCELLED`).
  cancelled,

  /// Out of memory (`LR_E_OOM`).
  outOfMemory,

  /// Anything else (`LR_E_INTERNAL` or an unknown status).
  internal,
}

/// A libreader call returned a non-OK status. [message] is libreader's `lr_last_error()` text.
final class ReaderException implements Exception {
  const ReaderException(this.error, this.message);

  final ReaderError error;
  final String message;

  @override
  String toString() => 'ReaderException(${error.name}): $message';
}
