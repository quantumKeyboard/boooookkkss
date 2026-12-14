import 'package:domain/domain.dart';

/// Tuning for [LibraryIndexer] (docs/modules/indexer.md).
final class IndexerConfig {
  const IndexerConfig({
    this.probeEngines,
    this.coverMaxW = 400,
    this.coverMaxH = 600,
    this.debounce = const Duration(seconds: 1),
  });

  /// How many engines open books at once; null = `min(4, max(1, cores - 1))`.
  final int? probeEngines;
  final int coverMaxW, coverMaxH;

  /// Quiet time after a folder change before the root is rescanned.
  final Duration debounce;
}

/// One supported file found under a root.
final class FoundFile {
  const FoundFile({
    required this.path,
    required this.shelfPath,
    required this.sizeBytes,
    required this.mtimeMs,
  });

  final String path;

  /// Folder relative to the root, `/`-separated; `''` for a file directly in the root.
  final String shelfPath;
  final int sizeBytes;
  final int mtimeMs;

  @override
  String toString() => 'FoundFile($path, "$shelfPath", $sizeBytes)';
}

/// A path the scan could not read, and why.
final class ScanError {
  const ScanError(this.path, this.message);

  final String path;
  final String message;

  @override
  String toString() => '$path: $message';
}

/// What a folder walk found.
final class FolderScan {
  const FolderScan(this.files, this.errors);

  final List<FoundFile> files;
  final List<ScanError> errors;
}

/// The outcome of one [LibraryIndexer.scan].
final class ScanReport {
  const ScanReport({
    this.found = 0,
    this.added = 0,
    this.moved = 0,
    this.updated = 0,
    this.unchanged = 0,
    this.gone = 0,
    this.duplicates = const [],
    this.errors = const [],
    this.elapsed = Duration.zero,
  });

  final int found, added, moved, updated, unchanged, gone;

  /// Paths ignored because their hash is already indexed from another path.
  final List<String> duplicates;
  final List<ScanError> errors;
  final Duration elapsed;

  @override
  String toString() =>
      'ScanReport(found $found, added $added, moved $moved, updated $updated, '
      'unchanged $unchanged, gone $gone, duplicates ${duplicates.length}, '
      'errors ${errors.length}, ${elapsed.inMilliseconds} ms)';
}

/// Progress of the indexer, for the UI's status line and the tests.
sealed class IndexEvent {
  const IndexEvent(this.root);

  final WatchedRoot root;
}

final class ScanStarted extends IndexEvent {
  const ScanStarted(super.root);
}

final class ScanProgress extends IndexEvent {
  const ScanProgress(super.root, this.done, this.total);

  final int done, total;
}

final class ScanFinished extends IndexEvent {
  const ScanFinished(super.root, this.report);

  final ScanReport report;
}
