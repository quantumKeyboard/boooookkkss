import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:boooookkkss/features/dictionary/vocab_providers.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:boooookkkss/shell/continue_reading.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// The pill's book in the shell goldens.
const testReading = ContinueReading(
  bookId: 'pp',
  title: 'Pride and Prejudice',
  percent: 0.22,
);

/// Overrides that keep widget tests away from plugins and the database: no recent books, and the pill
/// shows [reading] (none when null).
List<Override> appTestOverrides({
  List<Book> recent = const [],
  ContinueReading? reading = testReading,

  /// False when the test supplies its own library providers.
  bool stubLibrary = true,

  /// The saved words every book has (the detail screen counts them).
  List<VocabCard> bookVocab = const [],
}) => [
  libraryStartupProvider.overrideWith((ref) async {}),
  annotationAutoSyncProvider.overrideWith((ref) async => null),
  notesMigrationProvider.overrideWith((ref) async => null),
  autoSyncEnabledProvider.overrideWith((ref) => Stream.value(false)),
  // No database stream in widget tests unless a test brings its own.
  bookVocabProvider.overrideWith((ref, bookId) => Stream.value(bookVocab)),
  // No sessions and no chapter lengths: the stats providers stay off the database.
  sessionsProvider.overrideWith((ref) => Stream.value(const [])),
  progressPercentsProvider.overrideWith((ref) => Stream.value(const [])),
  allBookTitlesProvider.overrideWith((ref) => Stream.value(const {})),
  chapterLengthsProvider.overrideWith((ref, id) => Stream.value(null)),
  if (stubLibrary) ...[
    // The sidebar and the Library read these; keep them off the database.
    shelfCountsProvider.overrideWith((ref) => Stream.value(const [])),
    libraryEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    watchedRootsProvider.overrideWith((ref) => Stream.value(const [])),
    collectionsProvider.overrideWith((ref) => Stream.value(const [])),
    tagsProvider.overrideWith((ref) => Stream.value(const [])),
    scanStatusProvider.overrideWith((ref) => Stream.value(null)),
  ],
  recentBooksProvider.overrideWith((ref) => Stream.value(recent)),
  continueReadingProvider.overrideWithValue(reading),
];
