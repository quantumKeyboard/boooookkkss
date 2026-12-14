import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The book in progress the pill offers to reopen.
final class ContinueReading {
  const ContinueReading({required this.title, required this.page});

  final String title;
  final int page;

  String get caption => 'Continue reading from page $page';
}

/// Fake until the library and reading progress exist (Phases 3–4). Null hides the pill.
final continueReadingProvider = Provider<ContinueReading?>(
  (ref) => const ContinueReading(title: 'Pride and Prejudice', page: 22),
);
