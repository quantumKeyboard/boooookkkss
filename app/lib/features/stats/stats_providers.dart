import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common/pending_deletes.dart';
import '../library/library_providers.dart' show libraryEntriesProvider;
import '../reader/reader_providers.dart';
import 'chapter_lengths_scanner.dart';
import 'session_recorder.dart' show clockProvider;

/// Every live reading session of every device, newest first.
final sessionsProvider = StreamProvider<List<ReadingSession>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  yield* db.sessions.watchAll().map(
    (l) => [
      for (final s in l)
        if (!hidden.contains(s.id)) s,
    ],
  );
});

/// The live sessions of one book, newest first.
final bookSessionsProvider =
    StreamProvider.family<List<ReadingSession>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      final hidden = ref.watch(
        pendingDeletesProvider,
      ); // deleted, still undoable
      yield* db.sessions
          .watchBook(bookId)
          .map(
            (l) => [
              for (final s in l)
                if (!hidden.contains(s.id)) s,
            ],
          );
    });

/// The reading speed to use for [bookId] (its own sessions, else everyone's); null without enough reading.
final readingSpeedProvider = Provider.family<ReadingSpeed?, String>((
  ref,
  bookId,
) {
  final sessions = ref.watch(sessionsProvider).value;
  if (sessions == null) return null;
  return estimateSpeed(bookId: bookId, sessions: sessions);
});

/// Time left in [bookId] and the number of sessions the speed comes from; null while any input is missing (no
/// chapter lengths yet, no speed, no text).
final bookRemainingProvider =
    Provider.family<({Duration time, int sessions})?, String>((ref, bookId) {
      final lengths = ref.watch(chapterLengthsProvider(bookId)).value;
      final speed = ref.watch(readingSpeedProvider(bookId));
      if (lengths == null || speed == null || lengths.total == 0) return null;
      final anchor = ref.watch(bookProgressProvider(bookId)).value?.anchor;
      final done = anchor == null ? 0 : lengths.charsBefore(anchor);
      final time = remainingTime(
        remainingChars: lengths.total - done,
        speed: speed,
      );
      return time == null ? null : (time: time, sessions: speed.sessions);
    });

/// Every number of the Stats page, from all devices' sessions and the saved progress of every book. Recomputed when
/// either changes (not at midnight: the page is rebuilt when it is opened again).
final statsSummaryProvider = Provider<StatsSummary>((ref) {
  final sessions = ref.watch(sessionsProvider).value ?? const [];
  final entries = ref.watch(libraryEntriesProvider).value ?? const [];
  return computeStats(
    sessions: sessions,
    finishedPercents: [for (final e in entries) e.percent ?? 0],
    now: ref.watch(clockProvider)(),
  );
});
