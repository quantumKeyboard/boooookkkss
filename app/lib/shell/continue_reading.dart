import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/reader/reader_providers.dart';

/// The book in progress the pill offers to reopen.
final class ContinueReading {
  const ContinueReading({
    required this.bookId,
    required this.title,
    required this.percent,
  });

  final String bookId;
  final String title;

  /// 0..1.
  final double percent;

  /// Pages depend on the layout, so the pill shows how far through the book you are.
  String get caption => 'Continue reading · ${(percent * 100).round()} %';
}

/// The most recently opened book and its progress; null (no pill) until a book has been opened.
final continueReadingProvider = Provider<ContinueReading?>((ref) {
  final recent = ref.watch(recentBooksProvider).value;
  if (recent == null || recent.isEmpty) return null;
  final book = recent.first;
  final progress = ref.watch(bookProgressProvider(book.id)).value;
  return ContinueReading(
    bookId: book.id,
    title: book.title ?? 'Untitled',
    percent: progress?.percent ?? 0,
  );
});
