import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../reader/reader_providers.dart';
import 'chapter_lengths_scanner.dart';

/// Every live reading session of every device, newest first.
final sessionsProvider = StreamProvider<List<ReadingSession>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.sessions.watchAll();
});

/// The live sessions of one book, newest first.
final bookSessionsProvider =
    StreamProvider.family<List<ReadingSession>, String>((ref, bookId) async* {
      final db = await ref.watch(appDatabaseProvider.future);
      yield* db.sessions.watchBook(bookId);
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
