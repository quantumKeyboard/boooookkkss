import 'dart:async';

import 'dart:ui' show AppExitResponse;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../notes/notes_migration.dart';
import '../notes/vocab_exporter.dart';
import '../reader/reader_providers.dart';
import 'annotation_providers.dart';

/// Rewrites a book's Markdown file after its annotations change (used for words too, keyed by lemma): one write per book [debounce] after its last change
/// (several quick edits → one write). Writes run one at a time; a change during a write schedules another. A failure
/// goes to [onError] and never stops the service. [flush] writes what is pending at once (app pause, exit).
final class AnnotationAutoSync {
  AnnotationAutoSync({
    required Stream<String> changes,
    required this.write,
    this.onError,
    this.debounce = const Duration(seconds: 1),
  }) {
    _sub = changes.listen(_changed);
  }

  final Future<void> Function(String bookId) write;
  final void Function(String bookId, Object error)? onError;
  final Duration debounce;

  late final StreamSubscription<String> _sub;
  final _timers = <String, Timer>{};
  Future<void> _queue = Future.value();
  var _closed = false;

  void _changed(String bookId) {
    if (_closed) return;
    _timers.remove(bookId)?.cancel();
    _timers[bookId] = Timer(debounce, () {
      _timers.remove(bookId);
      _enqueue(bookId);
    });
  }

  void _enqueue(String bookId) {
    _queue = _queue.then((_) async {
      try {
        await write(bookId);
      } on Object catch (e) {
        onError?.call(bookId, e);
      }
    });
  }

  /// Writes every pending change now instead of after its debounce (the app is going to the background or closing);
  /// completes when the writes are done.
  Future<void> flush() {
    final pending = _timers.keys.toList();
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    pending.forEach(_enqueue);
    return _queue;
  }

  /// Stops listening; pending changes are written first (not dropped).
  Future<void> dispose() async {
    _closed = true;
    await _sub.cancel();
    await flush();
  }
}

/// The two writers behind the one auto-sync switch: books (by book id) and words (by lemma).
final class NotesAutoSync {
  NotesAutoSync({required this.books, required this.words});

  final AnnotationAutoSync books;
  final AnnotationAutoSync words;

  /// Writes everything pending now; completes when the writes are done.
  Future<void> flush() => Future.wait([books.flush(), words.flush()]);

  /// Stops listening; pending changes are written first.
  Future<void> dispose() => Future.wait([books.dispose(), words.dispose()]);
}

/// Whether auto-sync is on (`notes.autoSync` = "true").
final autoSyncEnabledProvider = StreamProvider<bool>((ref) async* {
  final settings = await ref.watch(notesSettingsProvider.future);
  yield* settings.watchAutoSync();
});

/// The last auto-sync failure, shown once in the Notes sheet (which clears it).
final autoSyncErrorProvider = NotifierProvider<AutoSyncError, String?>(
  AutoSyncError.new,
);

class AutoSyncError extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? message) => state = message;
}

/// How long after start (or turning auto-sync on) every annotated book is rewritten: catches up on changes made while
/// auto-sync was off or on another device, after the first screen has had the engine to itself.
const autoSyncCatchUpDelay = Duration(seconds: 5);

/// Runs [AnnotationAutoSync] while auto-sync is on and an export folder is set (null otherwise); kept alive by
/// [AutoSyncHost]. Shortly after it starts it rewrites every annotated book once (catch-up).
final annotationAutoSyncProvider = FutureProvider<NotesAutoSync?>((ref) async {
  if (!(ref.watch(autoSyncEnabledProvider).value ?? false)) return null;
  final db = await ref.watch(appDatabaseProvider.future);
  final folder = await ref.watch(exportFolderProvider.future);
  final exporter = await ref.watch(annotationExporterProvider.future);
  final vocab = await ref.watch(vocabExporterProvider.future);
  void failed(Object e) =>
      ref.read(autoSyncErrorProvider.notifier).set('Auto-sync failed: $e');
  final sync = NotesAutoSync(
    books: AnnotationAutoSync(
      changes: db.annotations.changes,
      write: (bookId) async {
        final target = await folder.current();
        if (target == null) return;
        await exporter.exportBook(bookId, target);
      },
      onError: (bookId, e) => failed(e),
    ),
    words: AnnotationAutoSync(
      changes: db.vocab.changes,
      write: (lemma) async {
        final target = await folder.current();
        if (target == null) return;
        await vocab.exportWord(lemma, target);
      },
      onError: (lemma, e) => failed(e),
    ),
  );
  final catchUp = Timer(autoSyncCatchUpDelay, () async {
    try {
      final target = await folder.current();
      if (target != null) {
        await exporter.exportAll(target);
        await vocab.exportAll(target);
      }
    } on Object catch (e) {
      failed(e);
    }
  });
  ref.onDispose(() {
    catchUp.cancel();
    unawaited(sync.dispose());
  });
  return sync;
});

/// The notes folder setting, as it changes.
final notesFolderProvider = StreamProvider<String?>((ref) async* {
  final settings = await ref.watch(notesSettingsProvider.future);
  yield* settings.watchFolder();
});

/// How long after start the move of Phase 5's flat exports into `Books/` waits (the same courtesy as the catch-up).
final notesMigrationDelayProvider = Provider<Duration>(
  (ref) => autoSyncCatchUpDelay,
);

/// Moves Phase 5's flat exports into `Books/` the first time a notes folder is used with the new layout (at start, or
/// when another folder is picked). A failure is shown once in the Notes sheet; the next start tries again.
final notesMigrationProvider = FutureProvider<MigrationResult?>((ref) async {
  if (ref.watch(notesFolderProvider).value == null) return null;
  final delay = ref.watch(notesMigrationDelayProvider);
  var cancelled = false;
  ref.onDispose(() => cancelled = true);
  await Future<void>.delayed(delay);
  if (cancelled) return null;
  final db = await ref.watch(appDatabaseProvider.future);
  final settings = await ref.watch(notesSettingsProvider.future);
  final folder = await ref.watch(exportFolderProvider.future);
  final exporter = await ref.watch(annotationExporterProvider.future);
  final target = await folder.current();
  if (target == null || cancelled) return null;
  final result = await NotesMigration(
    db: db,
    exporter: exporter,
    settings: settings,
  ).run(target);
  if (result.failures.isNotEmpty) {
    ref
        .read(autoSyncErrorProvider.notifier)
        .set(
          'Moving the old exports into Books/ failed: ${result.failures.first}',
        );
  }
  return result;
});

/// Keeps [annotationAutoSyncProvider] running under every route (the reader is outside the shell), and writes pending
/// changes at once when the app goes to the background or is closed. Wraps the app.
class AutoSyncHost extends ConsumerStatefulWidget {
  const AutoSyncHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AutoSyncHost> createState() => _AutoSyncHostState();
}

class _AutoSyncHostState extends ConsumerState<AutoSyncHost> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: _flush,
      onPause: _flush,
      onExitRequested: () async {
        await ref.read(annotationAutoSyncProvider).value?.flush();
        return AppExitResponse.exit;
      },
    );
  }

  void _flush() =>
      unawaited(ref.read(annotationAutoSyncProvider).value?.flush());

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(annotationAutoSyncProvider);
    ref.watch(notesMigrationProvider);
    return widget.child;
  }
}
