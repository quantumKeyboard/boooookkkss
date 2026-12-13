/// Dart API over libreader (MuPDF): open books, lay them out, map pages. No UI.
/// Contract: docs/modules/reader_ffi.md.
library;

export 'src/cover.dart';
export 'src/engine.dart' show BookDocument, ReaderEngine;
export 'src/errors.dart';
export 'src/tiles.dart' show TileRequestHandle;
