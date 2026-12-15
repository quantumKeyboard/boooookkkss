import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Writes a delete to the database.
typedef DeleteCommit = Future<void> Function();

/// How long a delete can be undone.
final undoWindowProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// The delete the user most recently made and may still undo (its [message] is shown in the undo banner of sheets,
/// where a snackbar would sit behind the scrim).
final lastDeletedProvider =
    NotifierProvider<LastDeleted, ({String id, String message})?>(
      LastDeleted.new,
    );

class LastDeleted extends Notifier<({String id, String message})?> {
  @override
  ({String id, String message})? build() => null;

  void set(String id, String message) => state = (id: id, message: message);
}

/// The ids hidden by a delete that can still be undone (T723). Lists and painters filter on it so an item vanishes at
/// once; the database is written only when the undo window ends, the screen is left or the app goes to the
/// background. Nothing reaches the op log during the window, so Undo needs no "restore" and no tombstone is ever
/// resurrected (docs/modules/stats.md: a tombstone wins).
final pendingDeletesProvider = NotifierProvider<PendingDeletes, Set<String>>(
  PendingDeletes.new,
);

class PendingDeletes extends Notifier<Set<String>> {
  final _entries = <String, ({Timer timer, DeleteCommit commit})>{};
  AppLifecycleListener? _lifecycle;
  var _disposed = false;

  @override
  Set<String> build() {
    _lifecycle = AppLifecycleListener(
      onInactive: () => unawaited(commitAll()),
      onHide: () => unawaited(commitAll()),
      onPause: () => unawaited(commitAll()),
      onDetach: () => unawaited(commitAll()),
    );
    ref.onDispose(() {
      _disposed = true;
      _lifecycle?.dispose();
      // Leaving the screen is a decision: write what is pending (the entries are not tracked any more).
      for (final e in _entries.values) {
        e.timer.cancel();
        unawaited(e.commit());
      }
      _entries.clear();
    });
    return const {};
  }

  /// Hides [id] and writes [commit] after the undo window. Scheduling an id that is already pending does nothing.
  void schedule(String id, DeleteCommit commit) {
    if (_entries.containsKey(id)) return;
    final timer = Timer(
      ref.read(undoWindowProvider),
      () => unawaited(_run(id)),
    );
    _entries[id] = (timer: timer, commit: commit);
    state = {...state, id};
  }

  /// Brings [id] back; nothing was written.
  void undo(String id) {
    final e = _entries.remove(id);
    if (e == null) return;
    e.timer.cancel();
    state = {...state}..remove(id);
  }

  Future<void> _run(String id) async {
    final e = _entries.remove(id);
    if (e == null) return;
    e.timer.cancel();
    try {
      await e.commit();
    } on Object catch (error, stack) {
      // The item comes back (it was never deleted); say so in the log rather than crash a timer.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'pending deletes',
          context: ErrorDescription('while writing a delete'),
        ),
      );
    } finally {
      // The repository stream now omits the item; until then the id keeps it hidden.
      if (!_disposed) state = {...state}..remove(id);
    }
  }

  /// Writes every pending delete now (leaving the screen, the app going to the background).
  Future<void> commitAll() =>
      Future.wait([for (final id in _entries.keys.toList()) _run(id)]);

  /// Whether [id] is waiting out its undo window.
  bool isPending(String id) => state.contains(id);
}
