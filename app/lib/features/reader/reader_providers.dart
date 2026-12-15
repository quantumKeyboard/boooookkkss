import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:reader_ffi/reader_ffi.dart';

import 'book_opener.dart';
import 'reader_fonts.dart';
import '../common/pending_deletes.dart';

/// The app's private support directory (database, fonts, copied books).
final appSupportDirProvider = FutureProvider<String>(
  (ref) async => (await getApplicationSupportDirectory()).path,
);

/// The app database, open for the app's lifetime.
final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final dir = await ref.watch(appSupportDirProvider.future);
  final db = await AppDatabase.open('$dir/boooookkkss.sqlite');
  ref.onDispose(db.close);
  return db;
});

/// The MuPDF engine with the bundled reader fonts registered (before any book opens: MuPDF caches fonts
/// per document).
final readerEngineProvider = FutureProvider<ReaderEngine>((ref) async {
  final dir = await ref.watch(appSupportDirProvider.future);
  final engine = await ReaderEngine.start();
  ref.onDispose(engine.dispose);
  await installReaderFonts(
    register: engine.registerFont,
    cacheDir: '$dir/fonts',
    bundle: rootBundle,
  );
  return engine;
});

/// Records picked files as books. Android copies them into app storage (picked files sit in a cache).
final bookOpenerProvider = FutureProvider<BookOpener>((ref) async {
  final dir = await ref.watch(appSupportDirProvider.future);
  return EngineBookOpener(
    engine: await ref.watch(readerEngineProvider.future),
    books: (await ref.watch(appDatabaseProvider.future)).books,
    booksDir: '$dir/books',
    copyIntoApp: defaultTargetPlatform == TargetPlatform.android,
  );
});

/// Books opened on this device, most recent first.
final recentBooksProvider = StreamProvider<List<Book>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final hidden = ref.watch(pendingDeletesProvider); // removed, still undoable
  yield* db.books.watchRecent().map(
    (l) => [
      for (final b in l)
        if (!hidden.contains(b.id)) b,
    ],
  );
});

/// Whether the reader's header shows progress and time left (T720). Off in widget tests that do not look at it: the
/// providers behind it are drift streams, whose timers a test's fake clock never fires.
final readerCaptionEnabledProvider = Provider<bool>((ref) => true);

/// A book's reading position.
final bookProgressProvider = StreamProvider.family<BookProgress?, String>((
  ref,
  bookId,
) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.progress.watch(bookId);
});

/// Asks the user for a book file; null when cancelled.
final pickBookFileProvider = Provider<Future<String?> Function()>(
  (ref) => _pickBookFile,
);

const _bookExtensions = ['epub', 'pdf', 'mobi', 'fb2', 'xps', 'cbz'];

Future<String?> _pickBookFile() async {
  // Android's picker filters by MIME type, and EPUB/FB2/MOBI often have none: offer every file there.
  final groups = defaultTargetPlatform == TargetPlatform.android
      ? const <XTypeGroup>[]
      : const [XTypeGroup(label: 'Books', extensions: _bookExtensions)];
  final file = await openFile(acceptedTypeGroups: groups);
  return file?.path;
}
