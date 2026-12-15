import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// Where the saved word of [card] is in [doc] now: its stored anchor when the book still has the word there, else the
/// place `reanchor` finds in the same chapter or the ones next to it (the book was re-edited or laid out another way);
/// null when it cannot be found, or the card has no anchored range. Reads chapter text: call it off the UI isolate's
/// critical path (the engine does the work).
Future<Anchor?> locateCard(BookDocument doc, VocabCard card) async {
  final range = card.range;
  final quote = range?.quote;
  if (range == null || quote == null || quote.isEmpty) return null;
  final chapter = range.start.chapter;
  if (chapter >= 0 && chapter < doc.info.chapterCount) {
    final len = await doc.chapterLength(chapter);
    final s = range.start.offset;
    if (s >= 0 && s <= len) {
      final at = await doc.chapterTextRange(
        chapter,
        s,
        (s + quote.length).clamp(s, len),
      );
      if (quoteMatches(range, at)) return range.start;
    }
  }
  for (final c in [chapter, chapter - 1, chapter + 1]) {
    if (c < 0 || c >= doc.info.chapterCount) continue;
    final text = await doc.chapterTextRange(c, 0, await doc.chapterLength(c));
    final found = reanchor(range, chapter: c, chapterText: text);
    if (found != null) {
      return Anchor(
        bookId: range.start.bookId,
        chapter: c,
        offset: found.start,
      );
    }
  }
  return null;
}
