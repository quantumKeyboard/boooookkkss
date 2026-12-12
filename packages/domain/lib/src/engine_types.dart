import 'anchor.dart';
import 'geometry.dart';

/// The document formats the engine can open.
enum BookFormat { pdf, epub, mobi, fb2, xps, cbz, image, txt, unknown }

/// What the engine reports about an opened document.
final class DocInfo {
  const DocInfo({
    required this.format,
    required this.reflowable,
    required this.chapterCount,
    required this.pageCount,
    required this.hasTextLayer,
    this.title,
    this.author,
  });

  final BookFormat format;
  final bool reflowable;
  final int chapterCount;
  final int pageCount;
  final bool hasTextLayer;
  final String? title;
  final String? author;

  @override
  bool operator ==(Object other) =>
      other is DocInfo &&
      other.format == format &&
      other.reflowable == reflowable &&
      other.chapterCount == chapterCount &&
      other.pageCount == pageCount &&
      other.hasTextLayer == hasTextLayer &&
      other.title == title &&
      other.author == author;

  @override
  int get hashCode => Object.hash(
    format,
    reflowable,
    chapterCount,
    pageCount,
    hasTextLayer,
    title,
    author,
  );

  @override
  String toString() =>
      'DocInfo(format: $format, reflowable: $reflowable, '
      'chapterCount: $chapterCount, pageCount: $pageCount, '
      'hasTextLayer: $hasTextLayer, title: $title, author: $author)';
}

/// The page box and font size a reflowable document is laid out with.
final class LayoutParams {
  const LayoutParams({
    required this.pageWidthPt,
    required this.pageHeightPt,
    required this.fontSizePt,
    this.userCss,
  });

  final double pageWidthPt;
  final double pageHeightPt;
  final double fontSizePt;
  final String? userCss;

  @override
  bool operator ==(Object other) =>
      other is LayoutParams &&
      other.pageWidthPt == pageWidthPt &&
      other.pageHeightPt == pageHeightPt &&
      other.fontSizePt == fontSizePt &&
      other.userCss == userCss;

  @override
  int get hashCode =>
      Object.hash(pageWidthPt, pageHeightPt, fontSizePt, userCss);

  @override
  String toString() =>
      'LayoutParams(pageWidthPt: $pageWidthPt, pageHeightPt: $pageHeightPt, '
      'fontSizePt: $fontSizePt, userCss: $userCss)';
}

/// A laid-out page: a page within a chapter.
final class Location {
  const Location({required this.chapter, required this.pageInChapter});

  final int chapter;
  final int pageInChapter;

  @override
  bool operator ==(Object other) =>
      other is Location &&
      other.chapter == chapter &&
      other.pageInChapter == pageInChapter;

  @override
  int get hashCode => Object.hash(chapter, pageInChapter);

  @override
  String toString() =>
      'Location(chapter: $chapter, pageInChapter: $pageInChapter)';
}

/// A request to render one tile: a pixel rectangle of a page at a scale.
final class TileRequest {
  const TileRequest({
    required this.page,
    required this.scale,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.invertText,
    required this.backgroundRgba,
  });

  final int page;
  final double scale;
  final int x;
  final int y;
  final int w;
  final int h;
  final bool invertText;
  final int backgroundRgba;

  @override
  bool operator ==(Object other) =>
      other is TileRequest &&
      other.page == page &&
      other.scale == scale &&
      other.x == x &&
      other.y == y &&
      other.w == w &&
      other.h == h &&
      other.invertText == invertText &&
      other.backgroundRgba == backgroundRgba;

  @override
  int get hashCode =>
      Object.hash(page, scale, x, y, w, h, invertText, backgroundRgba);

  @override
  String toString() =>
      'TileRequest(page: $page, scale: $scale, x: $x, y: $y, w: $w, h: $h, '
      'invertText: $invertText, backgroundRgba: $backgroundRgba)';
}

/// One UTF-16 code unit of page text, where it sits in the chapter text, and
/// its box on the page.
final class Glyph {
  const Glyph({
    required this.codeUnit,
    required this.chapter,
    required this.offset,
    required this.box,
  });

  final int codeUnit;
  final int chapter;
  final int offset;
  final Rect box;

  @override
  bool operator ==(Object other) =>
      other is Glyph &&
      other.codeUnit == codeUnit &&
      other.chapter == chapter &&
      other.offset == offset &&
      other.box == box;

  @override
  int get hashCode => Object.hash(codeUnit, chapter, offset, box);

  @override
  String toString() =>
      'Glyph(codeUnit: $codeUnit, chapter: $chapter, offset: $offset, '
      'box: $box)';
}

/// The text and image blocks of one page. Its lists are unmodifiable copies.
final class PageText {
  PageText({required List<Glyph> glyphs, required List<Rect> imageBlocks})
    : glyphs = List.unmodifiable(glyphs),
      imageBlocks = List.unmodifiable(imageBlocks);

  final List<Glyph> glyphs;
  final List<Rect> imageBlocks;

  @override
  bool operator ==(Object other) =>
      other is PageText &&
      _listEquals(other.glyphs, glyphs) &&
      _listEquals(other.imageBlocks, imageBlocks);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(glyphs), Object.hashAll(imageBlocks));

  /// Summarised: a page holds thousands of glyphs.
  @override
  String toString() =>
      'PageText(glyphs: ${glyphs.length}, imageBlocks: ${imageBlocks.length})';
}

/// One entry of a book's table of contents.
final class OutlineItem {
  const OutlineItem({
    required this.level,
    required this.title,
    required this.target,
  });

  final int level;
  final String title;
  final Anchor target;

  @override
  bool operator ==(Object other) =>
      other is OutlineItem &&
      other.level == level &&
      other.title == title &&
      other.target == target;

  @override
  int get hashCode => Object.hash(level, title, target);

  @override
  String toString() =>
      'OutlineItem(level: $level, title: $title, target: $target)';
}

/// A search match: UTF-16 offsets `[start, end)` in a chapter's text.
final class SearchHit {
  const SearchHit({
    required this.chapter,
    required this.start,
    required this.end,
  });

  final int chapter;
  final int start;
  final int end;

  @override
  bool operator ==(Object other) =>
      other is SearchHit &&
      other.chapter == chapter &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(chapter, start, end);

  @override
  String toString() => 'SearchHit(chapter: $chapter, start: $start, end: $end)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
