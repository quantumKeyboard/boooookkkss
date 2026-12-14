import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:watcher/watcher.dart';

import 'models.dart';
import 'probe.dart';
import 'scan_folder.dart';

/// Turns watched roots into library rows (docs/modules/indexer.md).
abstract interface class LibraryIndexer {
  /// [engineFactory] makes the engines that open books (one per probe slot; tests inject counting ones);
  /// [coversDir] is created when missing. Engines are started on the first scan that needs them.
  static Future<LibraryIndexer> start({
    required LibraryRepo library,
    required String coversDir,
    IndexerConfig config = const IndexerConfig(),
    Future<ReaderEngine> Function()? engineFactory,
  }) async {
    Directory(coversDir).createSync(recursive: true);
    return _LibraryIndexer(
      library,
      coversDir,
      config,
      engineFactory ?? () => ReaderEngine.start(),
    );
  }

  Stream<IndexEvent> get events;

  /// Walks, diffs and indexes one root. Calls for one root are serialised; the result is idempotent.
  Future<ScanReport> scan(WatchedRoot root);

  /// Scans every root of the library, one after the other.
  Future<List<ScanReport>> scanAll();

  /// Rescans [root] (debounced) when its folder changes. Idempotent per root id.
  Future<void> watch(WatchedRoot root);
  Future<void> unwatch(String rootId);

  /// Stops the watchers, finishes running scans and disposes the engines.
  Future<void> dispose();
}

final class _LibraryIndexer implements LibraryIndexer {
  _LibraryIndexer(this._library, this._coversDir, this._config, this._factory);

  final LibraryRepo _library;
  final String _coversDir;
  final IndexerConfig _config;
  final Future<ReaderEngine> Function() _factory;

  final _events = StreamController<IndexEvent>.broadcast();
  final _engines = <ReaderEngine>[];
  final _chains = <String, Future<Object?>>{};
  final _watchers = <String, _Watch>{};
  var _disposed = false;

  int get _slots =>
      _config.probeEngines ??
      math.min(4, math.max(1, Platform.numberOfProcessors - 1));

  @override
  Stream<IndexEvent> get events => _events.stream;

  Future<ReaderEngine> _engine(int slot) async {
    while (_engines.length <= slot) {
      _engines.add(await _factory());
    }
    return _engines[slot];
  }

  @override
  Future<ScanReport> scan(WatchedRoot root) {
    if (_disposed) throw StateError('LibraryIndexer was disposed');
    final previous = _chains[root.id] ?? Future<Object?>.value();
    final run = previous
        .then<Object?>((_) => null, onError: (Object _) => null)
        .then((_) => _scan(root));
    _chains[root.id] = run.then<Object?>(
      (_) => null,
      onError: (Object _) => null,
    );
    return run;
  }

  @override
  Future<List<ScanReport>> scanAll() async => [
    for (final root in await _library.roots()) await scan(root),
  ];

  Future<ScanReport> _scan(WatchedRoot root) async {
    final clock = Stopwatch()..start();
    _emit(ScanStarted(root));
    final walk = await scanFolder(root.path);
    final known = await _library.filesOfRoot(root.id);
    final knownByPath = {for (final f in known) f.localPath: f};
    final foundPaths = {for (final f in walk.files) f.path};

    final seenBooks = <String>{};
    final claimed = <String>{}; // hashes taken by a file of this scan
    final duplicates = <String>[];
    final errors = [...walk.errors];
    var added = 0, moved = 0, updated = 0, unchanged = 0;

    // Files whose path, size and mtime are as recorded are not read at all.
    final work = Queue<FoundFile>();
    for (final f in walk.files) {
      final k = knownByPath[f.path];
      if (k != null &&
          k.sizeBytes == f.sizeBytes &&
          k.mtimeMs == f.mtimeMs &&
          k.presence == BookPresence.local) {
        seenBooks.add(k.bookId);
        claimed.add(k.partialHash);
        unchanged++;
      } else {
        work.add(f);
      }
    }

    final total = work.length;
    var done = 0;
    Future<void> worker(int slot) async {
      ReaderEngine? engine;
      while (work.isNotEmpty) {
        final file = work.removeFirst();
        try {
          final hashed = await hashFile(file.path);
          final hash = hashed.hash;
          if (!claimed.add(hash)) {
            duplicates.add(file.path);
          } else {
            final existing =
                known.where((k) => k.partialHash == hash).firstOrNull ??
                await _library.fileByHash(hash);
            final stillThere =
                existing != null &&
                existing.localPath != file.path &&
                existing.presence == BookPresence.local &&
                (foundPaths.contains(existing.localPath) ||
                    File(existing.localPath).existsSync());
            if (stillThere) {
              claimed.remove(hash);
              duplicates.add(file.path);
            } else if (existing != null && existing.hasCover) {
              await _library.touchFile(
                bookId: existing.bookId,
                localPath: file.path,
                shelfPath: file.shelfPath,
                sizeBytes: hashed.size,
                mtimeMs: file.mtimeMs,
                rootId: root.id,
              );
              seenBooks.add(existing.bookId);
              if (existing.localPath == file.path) {
                updated++;
              } else {
                moved++;
              }
            } else {
              engine ??= await _engine(slot);
              final probed = await probeBook(
                engine: engine,
                path: file.path,
                partialHash: hash,
                coversDir: _coversDir,
                config: _config,
              );
              final book = await _library.upsertIndexed(
                IndexedBook(
                  partialHash: hash,
                  format: probed.format,
                  localPath: file.path,
                  sizeBytes: hashed.size,
                  mtimeMs: file.mtimeMs,
                  rootId: root.id,
                  shelfPath: file.shelfPath,
                  title: probed.title,
                  author: probed.author,
                  coverPath: probed.coverPath,
                  dominantColor: probed.dominantColor,
                  hasTextLayer: probed.hasTextLayer,
                ),
              );
              seenBooks.add(book.id);
              if (existing == null) {
                added++;
              } else {
                updated++;
              }
            }
          }
        } on ProbeFailure catch (e) {
          errors.add(ScanError(file.path, e.message));
          final k = knownByPath[file.path];
          if (k != null) {
            seenBooks.add(k.bookId); // present but unreadable: not gone
          }
        } on Object catch (e) {
          errors.add(ScanError(file.path, '$e'));
          final k = knownByPath[file.path];
          if (k != null) {
            seenBooks.add(k.bookId);
          }
        }
        done++;
        _emit(ScanProgress(root, done, total));
      }
    }

    final workers = math.min(_slots, total);
    await Future.wait([for (var i = 0; i < workers; i++) worker(i)]);

    final gone = [
      for (final k in known)
        if (!seenBooks.contains(k.bookId) && k.presence == BookPresence.local)
          k.bookId,
    ];
    await _library.markGone(gone);

    final report = ScanReport(
      found: walk.files.length,
      added: added,
      moved: moved,
      updated: updated,
      unchanged: unchanged,
      gone: gone.length,
      duplicates: duplicates,
      errors: errors,
      elapsed: clock.elapsed,
    );
    _emit(ScanFinished(root, report));
    return report;
  }

  void _emit(IndexEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  @override
  Future<void> watch(WatchedRoot root) async {
    if (_disposed || _watchers.containsKey(root.id)) return;
    final w = _Watch(root, _config.debounce, () {
      if (!_disposed) {
        unawaited(scan(root).then((_) {}, onError: (Object _) {}));
      }
    });
    _watchers[root.id] = w;
    await w.ready;
  }

  @override
  Future<void> unwatch(String rootId) async {
    await _watchers.remove(rootId)?.cancel();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final w in _watchers.values) {
      await w.cancel();
    }
    _watchers.clear();
    await Future.wait(_chains.values);
    for (final e in _engines) {
      await e.dispose();
    }
    _engines.clear();
    await _events.close();
  }
}

final class _Watch {
  _Watch(WatchedRoot root, Duration debounce, void Function() onChange) {
    final watcher = DirectoryWatcher(root.path);
    ready = watcher.ready.then<void>((_) {}, onError: (Object _) {});
    _sub = watcher.events.listen(
      (_) {
        _timer?.cancel();
        _timer = Timer(debounce, onChange);
      },
      onError: (Object _) {}, // a vanished folder: the next scan reports it
    );
  }

  late final StreamSubscription<WatchEvent> _sub;

  /// Completes when the folder's initial listing is done: changes after it are reported.
  late final Future<void> ready;
  Timer? _timer;

  Future<void> cancel() async {
    _timer?.cancel();
    await _sub.cancel();
  }
}
