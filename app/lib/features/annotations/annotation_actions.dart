import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// [start, end) with its quote, prefix and suffix (ADR 0004), reading only a window of chapter text around it
/// (chapter text can be megabytes long). A range across chapters takes its quote and prefix from the first
/// chapter and its suffix from the last.
Future<TextRange> captureRange(
  BookDocument doc,
  Anchor start,
  Anchor end,
) async {
  final startLen = await doc.chapterLength(start.chapter);
  final sameChapter = start.chapter == end.chapter;
  final endLen = sameChapter ? startLen : await doc.chapterLength(end.chapter);
  final s = start.offset.clamp(0, startLen);
  final e = sameChapter ? end.offset.clamp(s, startLen) : startLen;
  // A window wide enough for the quote and the context on both sides (+1 so a surrogate pair is never cut).
  final from = (s - contextLength - 1).clamp(0, startLen);
  final quoteEnd = s == e
      ? s + pointQuoteLength
      : (e - s > maxQuoteLength ? s + maxQuoteLength : e);
  final to = ((sameChapter && e > quoteEnd ? e : quoteEnd) + contextLength + 1)
      .clamp(s, startLen);
  final window = await doc.chapterTextRange(start.chapter, from, to);
  final local = rangeWithContext(
    bookId: start.bookId,
    chapter: start.chapter,
    start: s - from,
    end: e - from,
    chapterText: window,
  );
  var suffix = local.suffix;
  if (!sameChapter) {
    final eo = end.offset.clamp(0, endLen);
    suffix = await doc.chapterTextRange(
      end.chapter,
      eo,
      (eo + contextLength).clamp(eo, endLen),
    );
  }
  return TextRange(
    start: Anchor(bookId: start.bookId, chapter: start.chapter, offset: s),
    end: sameChapter
        ? Anchor(bookId: start.bookId, chapter: start.chapter, offset: e)
        : end,
    quote: local.quote,
    prefix: local.prefix,
    suffix: suffix,
  );
}

/// The chapter text of [start, end), chapters joined by a blank line.
Future<String> rangeText(BookDocument doc, Anchor start, Anchor end) async {
  final parts = <String>[];
  for (var c = start.chapter; c <= end.chapter; c++) {
    final len = await doc.chapterLength(c);
    final s = c == start.chapter ? start.offset.clamp(0, len) : 0;
    final e = c == end.chapter ? end.offset.clamp(s, len) : len;
    parts.add(await doc.chapterTextRange(c, s, e));
  }
  return parts.join('\n\n');
}

/// The full text of each of [annotations] in [doc] (chapters joined as by [rangeText]): id → text. The engine reads
/// chapter text off the UI isolate.
Future<Map<String, String>> readFullTexts(
  BookDocument doc,
  List<Annotation> annotations,
) async => {
  for (final a in annotations)
    a.id: await rangeText(doc, a.range.start, a.range.end),
};

/// What the selection toolbar and the note sheet do to a book's annotations.
final class AnnotationActions {
  AnnotationActions({required this.repo, required this.doc});

  final AnnotationsRepo repo;
  final BookDocument doc;

  /// A new highlight over [start, end).
  Future<Annotation> highlight(
    Anchor start,
    Anchor end,
    HighlightColor color, {
    String? note,
  }) async {
    final range = await captureRange(doc, start, end);
    final hasNote = note != null && note.trim().isNotEmpty;
    return repo.add(
      bookId: start.bookId,
      kind: hasNote ? AnnotationKind.note : AnnotationKind.highlight,
      range: range,
      color: color,
      note: hasNote ? note.trim() : null,
    );
  }

  Future<void> recolor(Annotation a, HighlightColor color) =>
      repo.update(a.copyWith(color: color));

  /// Sets or clears [a]'s note: a blank note turns a note back into a highlight.
  Future<void> setNote(Annotation a, String note) {
    final text = note.trim();
    return repo.update(
      text.isEmpty
          ? a.copyWith(kind: AnnotationKind.highlight, clearNote: true)
          : a.copyWith(kind: AnnotationKind.note, note: text),
    );
  }

  Future<void> delete(Annotation a) => repo.delete(a.id);

  /// A bookmark at [at] (a point; its quote is the text after it).
  Future<Annotation> bookmark(Anchor at) async => repo.add(
    bookId: at.bookId,
    kind: AnnotationKind.bookmark,
    range: await captureRange(doc, at, at),
  );
}
