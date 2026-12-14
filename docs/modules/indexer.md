# Module: indexer

**Status:** FINAL (Phase 4) · **Path:** `packages/indexer/` (a Flutter package: it drives `reader_ffi`) ·
**Depends on:** domain, data, reader_ffi, `image`, `watcher`

## Responsibility
Turns a **watched root** (a folder on disk) into rows in the library: every supported file becomes a **book**
(identity = partial hash), carries the **shelf path** of the folder it sits in, and gets metadata, a cover
thumbnail and a dominant colour. No UI. Never touches the UI isolate with IO or FFI.

## Rules
- **Identity.** `books.id` is a UUIDv7 made when the partial hash is first seen (`LibraryRepo.upsertIndexed`). The
  hash is `partialHash(size, first 64 KB, last 64 KB)` (domain). Moving or renaming a file changes its path, not its
  hash, so the book keeps its id, progress and annotations. Two files with one hash are one book: the first path seen
  wins, later copies are reported as `duplicates` and ignored.
- **Supported files:** `.epub .pdf .mobi .fb2 .xps .cbz` (case-insensitive). No TXT (ADR 0011). Folders whose name
  starts with `.` or `$`, and symlinks to folders, are not walked. An unreadable folder or file is reported in
  `ScanReport.errors` and the scan goes on.
- **Shelf path** of a file = its folder relative to the root with `/` separators; `''` for a file directly in the root.
  Every folder that holds at least one book is a shelf (`LibraryRepo.watchShelves`).
- **Incremental.** A file whose (path, size, mtime) equal its `book_files` row is not read at all (a rescan of an
  unchanged library touches the disk with one directory walk). A file with a new path or changed size/mtime is
  hashed; if the hash is known and the book already has a cover, only the path/shelf/mtime are updated (a move
  costs one 128 KB read). Only a new hash, or a hash with no cover yet, is opened.
- **Gone files.** A `book_files` row of the root whose path was not seen, and whose book was not found at a new
  path, becomes `presence = cloud` (DESIGN §4.2 cloud-only state). It turns `local` again if the file comes back.
- **Covers.** `BookDocument.cover(maxW: 400, maxH: 600)` → JPEG (quality 85) at `<coversDir>/<partialHash>.jpg`;
  `books.coverPath` holds only the file name (`<partialHash>.jpg`), never an absolute path (the column syncs; ADR 0012).
  A book with no cover (`cover()` null, or the render failed) keeps `coverPath = null` and shows the fallback tile.
- **Dominant colour.** The cover pixels are quantised to 16 colours (4 levels per channel is too coarse; use a
  median-cut or 5-bit histogram + merge), the most populous bucket that is not near-black (luma < 24) or near-white
  (luma > 232) wins; none → `null` (the UI uses `tealDeep`). Stored as ARGB int.
- **Metadata.** `title`/`author` from `DocInfo`; when absent, title = file name without extension, author null.
  `hasTextLayer` = `DocInfo.hasTextLayer`. `charCount` stays null (Phase 7).
- **Parallelism.** `IndexerConfig.probeEngines` (default `min(4, max(1, cores - 1))`) `ReaderEngine`s, each with
  its own helper isolate, open books concurrently; hashing and JPEG/colour work run in `Isolate.run`. The
  coordinator itself only awaits.
- **Watching.** Desktop: `watcher`'s `DirectoryWatcher` per root, events debounced 1 s, then `scan(root)`. Android has
  no watcher: the app mirrors the SAF tree into app storage and calls `scan` on start and on resume (library module).

## Public API (contract)
```dart
final class IndexerConfig {
  const IndexerConfig({this.probeEngines, this.coverMaxW = 400, this.coverMaxH = 600,
                       this.debounce = const Duration(seconds: 1)});
  final int? probeEngines; final int coverMaxW, coverMaxH; final Duration debounce;
}

/// One supported file found under a root.
final class FoundFile { final String path; final String shelfPath; final int sizeBytes; final int mtimeMs; }

final class ScanReport {
  final int found, added, moved, updated, unchanged, gone;
  final List<String> duplicates;                  // paths ignored because their hash is already indexed
  final List<ScanError> errors;                   // path + message
  final Duration elapsed;
}

sealed class IndexEvent {}                        // for the UI's progress line and the tests
final class ScanStarted extends IndexEvent { final WatchedRoot root; }
final class ScanProgress extends IndexEvent { final WatchedRoot root; final int done, total; }
final class ScanFinished extends IndexEvent { final WatchedRoot root; final ScanReport report; }

abstract interface class LibraryIndexer {
  /// [engineFactory] makes a `ReaderEngine` per probe slot (tests inject fakes); [coversDir] is created if missing.
  static Future<LibraryIndexer> start({required LibraryRepo library, required String coversDir,
      IndexerConfig config, Future<ReaderEngine> Function() engineFactory = ReaderEngine.start});
  Stream<IndexEvent> get events;
  /// Walks, diffs and indexes one root. Calls for one root are serialised; the result is idempotent.
  Future<ScanReport> scan(WatchedRoot root);
  Future<List<ScanReport>> scanAll();             // every root in `LibraryRepo.watchRoots`
  /// Desktop only: rescans [root] (debounced) when its folder changes. Idempotent per root id.
  Future<void> watch(WatchedRoot root);
  Future<void> unwatch(String rootId);
  Future<void> dispose();                         // stops watchers, finishes running scans, disposes its engines
}

// Pure helpers (exported for tests):
Future<FolderScan> scanFolder(String rootPath);                      // files + errors; runs in an isolate
int? dominantColorOf(CoverImage cover);                            // ARGB, or null
Uint8List encodeCoverJpeg(CoverImage cover, {int quality = 85});
```

## Tests
- Unit: `scanFolder` (nesting, hidden folders, extension case, TXT ignored, unreadable folder), `dominantColorOf` (flat
  colours, mostly-black covers, near-white background with a coloured band), JPEG round-trip size.
- Indexer with the real engine on `fixtures/`: metadata + cover + colour of the EPUB, PDF, MOBI, FB2, CBZ fixtures;
  a corrupt file is an error, not a crash.
- Identity: move a file between folders → same `books.id`; rename → same id; delete → `presence = cloud`; restore →
  `local`; unchanged rescan reads no file (counting hook).
- **Budget (DESIGN §12):** a library of 1,000 generated books (tiny EPUBs and PDFs written by the test into a temp
  dir, never committed) indexes in < 60 s on desktop, and the rescan of the same library in < 5 s.
