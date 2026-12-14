import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'supported_formats.dart';

/// Turns a picked file into a [Book] the reader can open by id.
abstract interface class BookOpener {
  /// Hashes the file (partial hash), copies it into app storage when [copyIntoApp] (Android: picked files
  /// live in a cache that may be cleared), reads its metadata, refuses unsupported formats
  /// ([UnsupportedFormatException]) and records it with `BooksRepo.ensureOpened`. File work runs on a
  /// background isolate.
  Future<Book> openFile(String path);
}

final class EngineBookOpener implements BookOpener {
  EngineBookOpener({
    required this.engine,
    required this.books,
    required this.booksDir,
    required this.copyIntoApp,
  });

  final ReaderEngine engine;
  final BooksRepo books;

  /// Where copied books go: `<booksDir>/<partialHash>.<ext>`.
  final String booksDir;
  final bool copyIntoApp;

  @override
  Future<Book> openFile(String path) async {
    final dir = booksDir, copy = copyIntoApp;
    final file = await Isolate.run(() => hashAndPlace(path, dir, copy: copy));
    final doc = await engine.open(file.path);
    final DocInfo info;
    try {
      info = doc.info;
    } finally {
      await doc.close();
    }
    refuseUnsupported(info);
    return books.ensureOpened(
      partialHash: file.hash,
      format: info.format,
      localPath: file.path,
      sizeBytes: file.size,
      title: info.title,
      author: info.author,
    );
  }
}

/// The partial hash of the file at [path] and where the reader keeps it: [path] itself, or (with [copy])
/// `<booksDir>/<hash><ext>`, copied unless a file of the same size is already there. Blocking file IO:
/// call it on a background isolate.
({String hash, String path, int size}) hashAndPlace(
  String path,
  String booksDir, {
  required bool copy,
}) {
  final file = File(path);
  final raf = file.openSync();
  final String hash;
  final int size;
  try {
    size = raf.lengthSync();
    final chunk = math.min(size, partialHashChunkBytes);
    final head = raf.readSync(chunk);
    raf.setPositionSync(size - chunk);
    final tail = raf.readSync(chunk);
    hash = partialHash(size: size, head: head, tail: tail);
  } finally {
    raf.closeSync();
  }
  if (!copy) return (hash: hash, path: path, size: size);

  final dot = path.lastIndexOf('.');
  final sep = math.max(path.lastIndexOf('/'), path.lastIndexOf(r'\'));
  final ext = dot > sep ? path.substring(dot).toLowerCase() : '';
  final target = File('$booksDir${Platform.pathSeparator}$hash$ext');
  if (!(target.existsSync() && target.lengthSync() == size)) {
    target.parent.createSync(recursive: true);
    final tmp = file.copySync('${target.path}.tmp');
    tmp.renameSync(target.path);
  }
  return (hash: hash, path: target.path, size: size);
}
