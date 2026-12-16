import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../common/pending_deletes.dart';
import '../library/library_providers.dart' show libraryEntriesProvider;
import '../reader/reader_providers.dart';
import 'chapter_lengths_scanner.dart';
import 'session_recorder.dart' show clockProvider;

/// Every live reading session of every device, newest first.
final sessionsProvider = StreamProvider<List<ReadingSession>>((ref) async* {
  final hidden = ref.watch(pendingDeletesProvider); // deleted, still undoable
  final db = await ref.watch(appDatabaseProvider.future);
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
      final hidden = ref.watch(
        pendingDeletesProvider,
      ); // deleted, still undoable
      final db = await ref.watch(appDatabaseProvider.future);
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

/// The percent read of every book with a progress row, books removed from the library included, so "Books finished"
/// does not shrink when a finished book is removed (T730).
final progressPercentsProvider = StreamProvider<List<double>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.progress.watchAllPercents();
});

/// Book id → title of every book, removed ones included: the Stats page can still name them (T730).
final allBookTitlesProvider = StreamProvider<Map<String, String>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.books.watchTitles();
});

/// Every number of the Stats page, from all devices' sessions and the saved progress of every book. Recomputed when
/// either changes (not at midnight: the page is rebuilt when it is opened again).
final statsSummaryProvider = Provider<StatsSummary>((ref) {
  final sessions = ref.watch(sessionsProvider).value ?? const [];
  final percents = ref.watch(progressPercentsProvider).value ?? const [];
  return computeStats(
    sessions: sessions,
    finishedPercents: percents,
    now: ref.watch(clockProvider)(),
  );
});

/// The extra numbers of the Stats page (charts, records), one pass over the same sessions as [statsSummaryProvider].
final statsDetailProvider = Provider<StatsDetail>((ref) {
  final sessions = ref.watch(sessionsProvider).value ?? const [];
  return aggregateSessions(sessions: sessions, now: ref.watch(clockProvider)());
});

/// The same numbers for the sessions of one book (its stats page).
final bookStatsDetailProvider = Provider.family<StatsDetail, String>((
  ref,
  bookId,
) {
  final sessions = ref.watch(bookSessionsProvider(bookId)).value ?? const [];
  return aggregateSessions(sessions: sessions, now: ref.watch(clockProvider)());
});

/// The span of the reading-time chart.
enum ReadingRange { week, month, year }

/// The chosen [ReadingRange] (kept while the app runs).
final readingRangeProvider =
    NotifierProvider<ReadingRangeNotifier, ReadingRange>(
      ReadingRangeNotifier.new,
    );

class ReadingRangeNotifier extends Notifier<ReadingRange> {
  @override
  ReadingRange build() => ReadingRange.week;

  void choose(ReadingRange r) => state = r;
}

/// Book id → title for every book that ever had reading: library titles first, then the names kept for removed books.
final bookNamesProvider = Provider<Map<String, String>>((ref) {
  return {
    ...?ref.watch(allBookTitlesProvider).value,
    for (final e
        in ref.watch(libraryEntriesProvider).value ?? const <LibraryEntry>[])
      e.book.id: e.book.title ?? 'Untitled',
  };
});

/// The span of the Time per book panel.
enum BookRange { month, year, all }

/// The chosen [BookRange] (kept while the app runs).
final bookRangeProvider = NotifierProvider<BookRangeNotifier, BookRange>(
  BookRangeNotifier.new,
);

class BookRangeNotifier extends Notifier<BookRange> {
  @override
  BookRange build() => BookRange.all;

  void choose(BookRange r) => state = r;
}

/// Whether Time per book lists every book instead of the top eight.
final showAllBooksProvider = NotifierProvider<ShowAllBooksNotifier, bool>(
  ShowAllBooksNotifier.new,
);

class ShowAllBooksNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool v) => state = v;
}

/// Active time per book for [range], every book, longest first.
final timePerBookProvider = Provider.family<List<BookTime>, BookRange>((
  ref,
  range,
) {
  final sessions = ref.watch(sessionsProvider).value ?? const [];
  final today = DayKey.of(ref.watch(clockProvider)());
  return timePerBook(
    sessions,
    from: switch (range) {
      BookRange.month => DayKey(today.year, today.month, 1),
      BookRange.year => DayKey(today.year, 1, 1),
      BookRange.all => null,
    },
  );
});

/// The live sessions that started on [day] (local), newest first.
final daySessionsProvider = Provider.family<List<ReadingSession>, DayKey>((
  ref,
  day,
) {
  final all = ref.watch(sessionsProvider).value ?? const [];
  return [
    for (final s in all)
      if (DayKey.of(s.startedAt.toLocal()) == day) s,
  ];
});
