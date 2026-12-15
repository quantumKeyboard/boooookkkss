import 'dart:async';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reader_ffi/reader_ffi.dart';

import '../reader/reader_providers.dart';

/// Measures a book's chapter lengths (characters of chapter text per chapter) on a document handle of its own, so the
/// reader's chapter-text cache is not evicted, and saves them (docs/modules/stats.md, "ChapterLengthsScanner").
///
/// Resumable: a partial table is continued, never restarted. Every call runs in the engine's helper isolate.
final class ChapterLengthsScanner {
  ChapterLengthsScanner({
    required this.engine,
    required this.repo,
    this.startDelay = const Duration(seconds: 1),
    this.pause = const Duration(milliseconds: 5),
    this.saveEvery = 25,
  });

  final ReaderEngine engine;
  final ChapterLengthsRepo repo;

  /// Waits this long first, so the first page and tiles are not competing with the scan.
  final Duration startDelay;

  /// Between two chapters, so the reader's own calls get the document mutex.
  final Duration pause;

  /// A partial table is saved after this many chapters.
  final int saveEvery;

  /// Scans [path] for [bookId] unless its table is complete. Stops (saving what it has) once [cancelled] is true.
  /// Returns true when the table is complete afterwards.
  Future<bool> scan({
    required String bookId,
    required String path,
    required bool Function() cancelled,
  }) async {
    final known = await repo.get(bookId);
    if (known != null && known.complete) return true;
    if (startDelay > Duration.zero) await Future<void>.delayed(startDelay);
    if (cancelled()) return false;

    final doc = await engine.open(path);
    try {
      var info = doc.info;
      if (info.reflowable && info.chapterCount == 0) {
        // A reflowable book is not laid out at open: lay it out as the cover does to learn the chapter count.
        await doc.layout(
          const LayoutParams(
            pageWidthPt: 400,
            pageHeightPt: 600,
            fontSizePt: 12,
          ),
        );
        info = doc.info;
      }
      final count = info.chapterCount;
      if (!info.hasTextLayer) {
        await repo.save(
          bookId,
          ChapterLengths(List.filled(count, 0)),
          complete: true,
        );
        return true;
      }
      final lengths = <int>[
        if (known != null && known.lengths.chapterCount <= count)
          ...known.lengths.lengths,
      ];
      var sinceSave = 0;
      while (lengths.length < count) {
        if (cancelled()) {
          if (sinceSave > 0) {
            await repo.save(bookId, ChapterLengths(lengths), complete: false);
          }
          return false;
        }
        lengths.add(await _length(doc, lengths.length));
        if (++sinceSave >= saveEvery && lengths.length < count) {
          await repo.save(bookId, ChapterLengths(lengths), complete: false);
          sinceSave = 0;
        }
        if (pause > Duration.zero) await Future<void>.delayed(pause);
      }
      await repo.save(bookId, ChapterLengths(lengths), complete: true);
      return true;
    } finally {
      await doc.close();
    }
  }

  /// One chapter's length; a failing chapter is tried twice, then counts as empty (the table must complete).
  Future<int> _length(BookDocument doc, int chapter) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await doc.chapterLength(chapter);
      } on ReaderException {
        // try again, then give up on this chapter
      }
    }
    return 0;
  }
}

/// Characters of chapter text per chapter of [bookId]; null until the scan has finished.
final chapterLengthsProvider = StreamProvider.autoDispose
    .family<ChapterLengths?, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.chapterLengths.watchComplete(bookId);
    });

/// Whether the reader scans chapter lengths in the background; widget tests that use a fake engine turn it off.
final chapterScanEnabledProvider = Provider<bool>((ref) => true);

/// Delay before a scan starts; tests override it to zero.
final chapterScanDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 1),
);

/// Runs the scan of [bookId] while watched (the reader watches it while open) and stops when it is disposed.
final scanChapterLengthsProvider = FutureProvider.autoDispose
    .family<bool, String>((ref, bookId) async {
      final db = await ref.watch(appDatabaseProvider.future);
      final engine = await ref.watch(readerEngineProvider.future);
      final path = await db.books.localPath(bookId);
      if (path == null) return false;
      var stopped = false;
      ref.onDispose(() => stopped = true);
      return ChapterLengthsScanner(
        engine: engine,
        repo: db.chapterLengths,
        startDelay: ref.read(chapterScanDelayProvider),
      ).scan(bookId: bookId, path: path, cancelled: () => stopped);
    });
