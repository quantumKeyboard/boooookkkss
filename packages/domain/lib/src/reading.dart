import 'dart:typed_data';

import 'anchor.dart';
import 'engine_types.dart';

/// How a book is shown: continuous vertical scroll (default) or one page per screen.
enum ReadingMode { scroll, paged }

/// How a fixed-layout page is scaled into the viewport.
enum FixedFit { width, page }

/// Per-book reader settings, persisted as JSON (`reader.book.<bookId>`, `reader.defaults`).
///
/// Font and theme are referred to by design_system's stable ids; domain knows no fonts or colours.
final class ReaderPrefs {
  const ReaderPrefs({
    required this.mode,
    required this.themeId,
    required this.lightThemeId,
    required this.darkThemeId,
    required this.fontId,
    required this.sizePt,
    required this.lineHeight,
    required this.marginPt,
    required this.fit,
  });

  /// Built-in defaults (Ink, scroll, fit width). Implemented in T303.
  static ReaderPrefs get defaults => throw UnimplementedError('T303');

  final ReadingMode mode;
  final String themeId;
  final String lightThemeId;
  final String darkThemeId;
  final String fontId;
  final double sizePt;
  final double lineHeight;
  final double marginPt;
  final FixedFit fit;

  Map<String, Object?> toJson() => throw UnimplementedError('T303');

  /// Unknown or missing keys fall back to [defaults].
  static ReaderPrefs fromJson(Map<String, Object?> json) =>
      throw UnimplementedError('T303');
}

/// One laid-out page of a chapter, cropped to its content (ADR 0009).
final class PageExtent {
  const PageExtent({
    required this.firstOffset,
    required this.contentTop,
    required this.contentBottom,
  });

  /// Chapter-text offset of the page's first glyph; for a page with no text, the offset where the next text starts.
  final int firstOffset;

  /// Top and bottom of the page's content in points. Equal for an empty page.
  final double contentTop;
  final double contentBottom;

  double get height => contentBottom - contentTop;
}

/// The page-offset table of one chapter at one layout signature (DESIGN §8.3 rule 2).
final class ChapterPages {
  ChapterPages({
    required this.chapter,
    required this.firstPage,
    required List<PageExtent> pages,
  }) : pages = List.unmodifiable(pages);

  final int chapter;

  /// Absolute index of the chapter's first page in the current layout.
  final int firstPage;
  final List<PageExtent> pages;

  /// Sum of the cropped page heights.
  double get contentHeight => throw UnimplementedError('T303');

  /// Absolute index of the page that holds [offset].
  int pageForOffset(int offset) => throw UnimplementedError('T303');

  /// Versioned binary encoding for `layout_cache.pageOffsetsBlob`.
  Uint8List encode() => throw UnimplementedError('T303');
  static ChapterPages decode(Uint8List bytes) =>
      throw UnimplementedError('T303');
}

/// A book the app knows (DESIGN §11 `books`); Phase 4 adds library fields.
final class Book {
  const Book({
    required this.id,
    required this.partialHash,
    required this.format,
    required this.addedAt,
    this.title,
    this.author,
    this.lastOpenedAt,
  });

  /// UUIDv7, assigned when the book is first seen.
  final String id;
  final String partialHash;
  final BookFormat format;
  final String? title;
  final String? author;
  final DateTime addedAt;
  final DateTime? lastOpenedAt;
}

/// Where the reader is in a book.
final class BookProgress {
  const BookProgress({
    required this.anchor,
    required this.percent,
    required this.updatedAt,
  });

  final Anchor anchor;

  /// 0..1, for display only.
  final double percent;
  final DateTime updatedAt;
}
