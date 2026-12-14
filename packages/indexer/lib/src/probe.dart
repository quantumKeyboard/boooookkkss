import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'cover.dart';
import 'models.dart';

/// The partial hash and size of the file at [path]. Blocking file IO: call it on a background isolate
/// (see [hashFile]).
({String hash, int size}) hashFileSync(String path) {
  final raf = File(path).openSync();
  try {
    final size = raf.lengthSync();
    final chunk = math.min(size, partialHashChunkBytes);
    final head = raf.readSync(chunk);
    raf.setPositionSync(size - chunk);
    final tail = raf.readSync(chunk);
    return (hash: partialHash(size: size, head: head, tail: tail), size: size);
  } finally {
    raf.closeSync();
  }
}

/// [hashFileSync] on a background isolate.
Future<({String hash, int size})> hashFile(String path) =>
    Isolate.run(() => hashFileSync(path));

/// Why a file could not be indexed.
enum ProbeFailureKind { unreadable, unsupported, password, corrupt }

final class ProbeFailure implements Exception {
  const ProbeFailure(this.kind, this.message);

  final ProbeFailureKind kind;
  final String message;

  @override
  String toString() => 'ProbeFailure(${kind.name}): $message';
}

/// What opening a book told the indexer.
final class ProbedBook {
  const ProbedBook({
    required this.format,
    required this.title,
    required this.author,
    required this.hasTextLayer,
    required this.coverPath,
    required this.dominantColor,
  });

  final BookFormat format;
  final String title;
  final String? author;
  final bool hasTextLayer;

  /// File name in the covers directory; null when no cover could be made.
  final String? coverPath;

  /// ARGB or null.
  final int? dominantColor;
}

const _indexedFormats = {
  BookFormat.pdf,
  BookFormat.epub,
  BookFormat.mobi,
  BookFormat.fb2,
  BookFormat.xps,
  BookFormat.cbz,
};

/// The title a book gets when its metadata has none: the file name without its extension.
String titleFromPath(String path) {
  final name = path.substring(path.lastIndexOf(RegExp(r'[/\\]')) + 1);
  final dot = name.lastIndexOf('.');
  final base = dot > 0 ? name.substring(0, dot) : name;
  return base.trim().isEmpty ? name : base.trim();
}

/// The cover file name of a book: `<partialHash>.jpg` (ADR 0012).
String coverFileName(String partialHash) => '$partialHash.jpg';

/// Opens [path] with [engine], reads its info, lays a reflowable book out (so the page and text-layer facts
/// are real), renders the cover and writes it to [coversDir], and closes the book. A book that cannot be
/// opened, is encrypted or is not a supported format throws [ProbeFailure]. A cover that cannot be made is
/// not a failure: [ProbedBook.coverPath] is null.
Future<ProbedBook> probeBook({
  required ReaderEngine engine,
  required String path,
  required String partialHash,
  required String coversDir,
  IndexerConfig config = const IndexerConfig(),
}) async {
  final BookDocument doc;
  try {
    doc = await engine.open(path);
  } on ReaderException catch (e) {
    throw ProbeFailure(switch (e.error) {
      ReaderError.password => ProbeFailureKind.password,
      ReaderError.open => ProbeFailureKind.corrupt,
      _ => ProbeFailureKind.unreadable,
    }, e.message);
  }
  try {
    var info = doc.info;
    if (!_indexedFormats.contains(info.format)) {
      throw ProbeFailure(
        ProbeFailureKind.unsupported,
        '${info.format.name} books are not supported',
      );
    }
    CoverImage? cover;
    try {
      if (info.reflowable) {
        await doc.layout(
          const LayoutParams(
            pageWidthPt: 400,
            pageHeightPt: 600,
            fontSizePt: 12,
          ),
        );
        info = doc.info;
      }
      cover = await doc.cover(maxW: config.coverMaxW, maxH: config.coverMaxH);
    } on ReaderException {
      cover = null; // a damaged page: the book still indexes, with the fallback tile
    }
    String? coverPath;
    int? color;
    if (cover != null) {
      final name = coverFileName(partialHash);
      final c = cover;
      color = await Isolate.run(() {
        final bytes = encodeCoverJpeg(c);
        final target = File('$coversDir${Platform.pathSeparator}$name');
        target.parent.createSync(recursive: true);
        final tmp = File('${target.path}.tmp')..writeAsBytesSync(bytes);
        tmp.renameSync(target.path);
        return dominantColorOf(c);
      });
      coverPath = name;
    }
    final title = info.title?.trim();
    return ProbedBook(
      format: info.format,
      title: title == null || title.isEmpty ? titleFromPath(path) : title,
      author: info.author?.trim().isEmpty ?? true ? null : info.author!.trim(),
      hasTextLayer: info.hasTextLayer,
      coverPath: coverPath,
      dominantColor: color,
    );
  } finally {
    await doc.close();
  }
}
