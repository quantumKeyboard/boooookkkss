/// A position in a book's text, independent of layout.
///
/// [offset] is a UTF-16 code-unit offset into the chapter's text. For
/// fixed-layout books (PDF/XPS/CBZ) [chapter] is the page index.
///
/// Anchors order by [chapter], then [offset]. Anchors that differ only in
/// [bookId] are ordered by [bookId] last, so `compareTo` returns 0 exactly when
/// the anchors are `==`.
final class Anchor implements Comparable<Anchor> {
  const Anchor({
    required this.bookId,
    required this.chapter,
    required this.offset,
  });

  final String bookId;
  final int chapter;
  final int offset;

  @override
  int compareTo(Anchor other) {
    final byChapter = chapter.compareTo(other.chapter);
    if (byChapter != 0) return byChapter;
    final byOffset = offset.compareTo(other.offset);
    if (byOffset != 0) return byOffset;
    return bookId.compareTo(other.bookId);
  }

  @override
  bool operator ==(Object other) =>
      other is Anchor &&
      other.bookId == bookId &&
      other.chapter == chapter &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(bookId, chapter, offset);

  @override
  String toString() =>
      'Anchor(bookId: $bookId, chapter: $chapter, offset: $offset)';
}
