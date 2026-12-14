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
}) => [
  libraryStartupProvider.overrideWith((ref) async {}),
  recentBooksProvider.overrideWith((ref) => Stream.value(recent)),
  continueReadingProvider.overrideWithValue(reading),
];
