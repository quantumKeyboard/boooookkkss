import 'dart:async';

import 'package:data/data.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';
import 'annotation_providers.dart';

/// Rewrites a book's Markdown file after its annotations change: one write per book [debounce] after its last change
/// (several quick edits → one write). Writes run one at a time; a change during a write schedules another. A failure
/// goes to [onError] and never stops the service.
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
    _timers.remove(bookId)?.cancel();
    _timers[bookId] = Timer(debounce, () {
      _timers.remove(bookId);
      _queue = _queue.then((_) async {
        if (_closed) return;
        try {
          await write(bookId);
        } on Object catch (e) {
          onError?.call(bookId, e);
        }
      });
    });
  }

  /// Stops listening; pending changes are dropped, a running write finishes.
  Future<void> dispose() async {
    _closed = true;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    await _sub.cancel();
  }
}

/// Whether auto-sync is on (`annotations.autoSync` = "true").
final autoSyncEnabledProvider = StreamProvider<bool>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.settings
      .watch(SettingsKeys.annotationsAutoSync)
      .map((v) => v == 'true');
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

/// Runs [AnnotationAutoSync] while auto-sync is on and an export folder is set; watched by the app shell.
final annotationAutoSyncProvider = FutureProvider<void>((ref) async {
  if (!(ref.watch(autoSyncEnabledProvider).value ?? false)) return;
  final db = await ref.watch(appDatabaseProvider.future);
  final folder = await ref.watch(exportFolderProvider.future);
  final exporter = await ref.watch(annotationExporterProvider.future);
  final sync = AnnotationAutoSync(
    changes: db.annotations.changes,
    write: (bookId) async {
      final target = await folder.current();
      if (target == null) return;
      await exporter.exportBook(bookId, target);
    },
    onError: (bookId, e) =>
        ref.read(autoSyncErrorProvider.notifier).set('Auto-sync failed: $e'),
  );
  ref.onDispose(sync.dispose);
});

/// Keeps [annotationAutoSyncProvider] running under every route (the reader is outside the shell). Wraps the app.
class AutoSyncHost extends ConsumerWidget {
  const AutoSyncHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(annotationAutoSyncProvider);
    return child;
  }
}
