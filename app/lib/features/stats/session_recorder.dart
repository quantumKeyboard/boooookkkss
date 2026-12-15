import 'dart:async';

import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';
import 'chapter_lengths_scanner.dart';

/// "Now" for everything that records or shows time. Tests and integration tests override it with a clock they move.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Whether the reader records sessions; widget tests with a fake engine turn it off.
final sessionRecordingEnabledProvider = Provider<bool>((ref) => true);

/// Records the reading sessions of one open book: owns a [SessionTracker], feeds it input, position and lifecycle
/// events, and saves the row (docs/modules/stats.md, "SessionRecorder"). Every save goes through one queue, so rows
/// reach the database in order.
///
/// Saves: a local checkpoint every [checkpointEvery]; with an op on background, on the end of a session, on [dispose]
/// and every [opEvery] of a long session.
final class SessionRecorder {
  SessionRecorder({
    required this.bookId,
    required this.repo,
    required this.deviceId,
    required this.clock,
    required this.newId,
    this.config = const SessionTrackerConfig(),
    this.checkpointEvery = const Duration(seconds: 30),
    this.opEvery = const Duration(minutes: 5),
  }) {
    final now = clock();
    _tracker = _newTracker(now);
    _lastOp = now;
    if (checkpointEvery > Duration.zero) {
      _timer = Timer.periodic(checkpointEvery, (_) => checkpoint());
    }
  }

  final String bookId, deviceId;
  final SessionsRepo repo;
  final DateTime Function() clock;
  final String Function() newId;
  final SessionTrackerConfig config;
  final Duration checkpointEvery, opEvery;

  late SessionTracker _tracker;
  Timer? _timer;
  late DateTime _lastOp;
  Anchor? _position;
  var _disposed = false;
  var _queue = Future<void>.value();

  /// The book's chapter lengths once known (a complete table); until then `charsRead` stays 0.
  ChapterLengths? lengths;

  SessionTracker _newTracker(DateTime now) => SessionTracker(
    sessionId: newId(),
    bookId: bookId,
    deviceId: deviceId,
    now: now,
    config: config,
  );

  /// A pointer, wheel, key or page-turn event.
  void input() {
    if (_disposed) return;
    final now = clock();
    _tracker.input(now);
    _rollOver(now);
  }

  /// The anchor at the top of the screen (idempotent: the same anchor is not input).
  void position(Anchor top) {
    if (_disposed) return;
    final now = clock();
    _position = top;
    _tracker.position(top, now);
    _rollOver(now);
  }

  void lifecycle(AppLifecycleState state) {
    if (_disposed) return;
    final now = clock();
    if (state == AppLifecycleState.resumed) {
      _tracker.foreground(now);
      _rollOver(now);
    } else {
      _tracker.background(now);
      _save(_tracker, now, op: true);
    }
  }

  /// After a silence of `sessionBreak` the old session is final; the event that ended it starts the next one.
  void _rollOver(DateTime now) {
    if (!_tracker.ended) return;
    _save(_tracker, now, op: true);
    _tracker = _newTracker(now);
    _lastOp = now;
    final p = _position;
    if (p != null) _tracker.position(p, now);
  }

  /// The timer's job: a local checkpoint, with an op once [opEvery] has passed.
  void checkpoint() {
    if (_disposed) return;
    final now = clock();
    final op = now.difference(_lastOp) >= opEvery;
    _save(_tracker, now, op: op);
  }

  void _save(SessionTracker t, DateTime now, {required bool op}) {
    final row = t.snapshot(now, lengths: lengths);
    if (row == null) return;
    if (op) _lastOp = now;
    _queue = _queue.then((_) => repo.save(row, emitOp: op)).catchError((
      Object _,
    ) {
      // A failed write must not stop recording; the next checkpoint writes the larger row.
    });
  }

  /// The final save (leaving the reader). Completes when the queue has drained.
  Future<void> dispose() {
    if (_disposed) return _queue;
    final now = clock();
    final row = _tracker.close(now, lengths: lengths);
    _disposed = true;
    _timer?.cancel();
    if (row != null) {
      _queue = _queue.then((_) => repo.save(row)).catchError((Object _) {});
    }
    return _queue;
  }
}

/// The recorder of [bookId] while the reader watches it. Disposing it (leaving the reader) saves the final row.
final sessionRecorderProvider = FutureProvider.autoDispose
    .family<SessionRecorder, String>((ref, bookId) async {
      final db = await ref.watch(appDatabaseProvider.future);
      final recorder = SessionRecorder(
        bookId: bookId,
        repo: db.sessions,
        deviceId: await db.deviceId(),
        clock: ref.read(clockProvider),
        newId: db.newId,
      );
      ref.listen(chapterLengthsProvider(bookId), (_, next) {
        recorder.lengths = next.value;
      }, fireImmediately: true);
      final lifecycle = AppLifecycleListener(onStateChange: recorder.lifecycle);
      ref.onDispose(() {
        lifecycle.dispose();
        unawaited(recorder.dispose());
      });
      return recorder;
    });
