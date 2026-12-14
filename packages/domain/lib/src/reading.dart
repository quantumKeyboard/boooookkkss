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

  /// Built-in defaults: scroll, Ink (sun/moon toggles Paper and Ink), Literata 20 pt, line height 1.6,
  /// 28 pt margins, fit width. They match design_system's `ReaderThemes`/`ReaderTypography` defaults.
  static const defaults = ReaderPrefs(
    mode: ReadingMode.scroll,
    themeId: 'ink',
    lightThemeId: 'paper',
    darkThemeId: 'ink',
    fontId: 'literata',
    sizePt: 20,
    lineHeight: 1.6,
    marginPt: 28,
    fit: FixedFit.width,
  );

  final ReadingMode mode;
  final String themeId;

  /// The themes the sun/moon toggle switches between.
  final String lightThemeId;
  final String darkThemeId;
  final String fontId;
  final double sizePt;

  /// Unitless multiple of the font size.
  final double lineHeight;
  final double marginPt;
  final FixedFit fit;

  ReaderPrefs copyWith({
    ReadingMode? mode,
    String? themeId,
    String? lightThemeId,
    String? darkThemeId,
    String? fontId,
    double? sizePt,
    double? lineHeight,
    double? marginPt,
    FixedFit? fit,
  }) => ReaderPrefs(
    mode: mode ?? this.mode,
    themeId: themeId ?? this.themeId,
    lightThemeId: lightThemeId ?? this.lightThemeId,
    darkThemeId: darkThemeId ?? this.darkThemeId,
    fontId: fontId ?? this.fontId,
    sizePt: sizePt ?? this.sizePt,
    lineHeight: lineHeight ?? this.lineHeight,
    marginPt: marginPt ?? this.marginPt,
    fit: fit ?? this.fit,
  );

  Map<String, Object?> toJson() => {
    'mode': mode.name,
    'theme': themeId,
    'lightTheme': lightThemeId,
    'darkTheme': darkThemeId,
    'font': fontId,
    'sizePt': sizePt,
    'lineHeight': lineHeight,
    'marginPt': marginPt,
    'fit': fit.name,
  };

  /// Each missing, unknown or mistyped key falls back to [defaults].
  static ReaderPrefs fromJson(Map<String, Object?> json) {
    const d = defaults;
    String str(String key, String fallback) =>
        json[key] is String ? json[key]! as String : fallback;
    double number(String key, double fallback) =>
        json[key] is num ? (json[key]! as num).toDouble() : fallback;
    T byName<T extends Enum>(List<T> values, String key, T fallback) =>
        values.where((v) => v.name == json[key]).firstOrNull ?? fallback;
    return ReaderPrefs(
      mode: byName(ReadingMode.values, 'mode', d.mode),
      themeId: str('theme', d.themeId),
      lightThemeId: str('lightTheme', d.lightThemeId),
      darkThemeId: str('darkTheme', d.darkThemeId),
      fontId: str('font', d.fontId),
      sizePt: number('sizePt', d.sizePt),
      lineHeight: number('lineHeight', d.lineHeight),
      marginPt: number('marginPt', d.marginPt),
      fit: byName(FixedFit.values, 'fit', d.fit),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReaderPrefs &&
      other.mode == mode &&
      other.themeId == themeId &&
      other.lightThemeId == lightThemeId &&
      other.darkThemeId == darkThemeId &&
      other.fontId == fontId &&
      other.sizePt == sizePt &&
      other.lineHeight == lineHeight &&
      other.marginPt == marginPt &&
      other.fit == fit;

  @override
  int get hashCode => Object.hash(
    mode,
    themeId,
    lightThemeId,
    darkThemeId,
    fontId,
    sizePt,
    lineHeight,
    marginPt,
    fit,
  );

  @override
  String toString() => 'ReaderPrefs(${toJson()})';
}

/// One laid-out page of a chapter, cropped to its content (ADR 0009).
final class PageExtent {
  PageExtent({
    required this.firstOffset,
    required this.contentTop,
    required this.contentBottom,
  }) {
    if (contentBottom < contentTop) {
      throw ArgumentError(
        'contentBottom ($contentBottom) is above contentTop ($contentTop)',
      );
    }
  }

  /// Chapter-text offset of the page's first glyph; for a page with no text, the offset where the next text
  /// starts (the chapter length at the chapter's end).
  final int firstOffset;

  /// Top and bottom of the page's content in points. Equal for an empty page.
  final double contentTop;
  final double contentBottom;

  /// The cropped height; 0 for an empty page.
  double get height => contentBottom - contentTop;

  @override
  bool operator ==(Object other) =>
      other is PageExtent &&
      other.firstOffset == firstOffset &&
      other.contentTop == contentTop &&
      other.contentBottom == contentBottom;

  @override
  int get hashCode => Object.hash(firstOffset, contentTop, contentBottom);

  @override
  String toString() => 'PageExtent($firstOffset, $contentTop..$contentBottom)';
}

/// The page-offset table of one chapter at one layout signature (DESIGN §8.3 rule 2).
final class ChapterPages {
  /// Throws [ArgumentError] for an empty [pages] list or first offsets that go backwards.
  ChapterPages({
    required this.chapter,
    required this.firstPage,
    required List<PageExtent> pages,
  }) : pages = List.unmodifiable(pages) {
    if (pages.isEmpty) throw ArgumentError('a chapter has at least one page');
    for (var i = 1; i < pages.length; i++) {
      if (pages[i].firstOffset < pages[i - 1].firstOffset) {
        throw ArgumentError('first offsets go backwards at page $i');
      }
    }
  }

  final int chapter;

  /// Absolute index of the chapter's first page in the current layout.
  final int firstPage;
  final List<PageExtent> pages;

  /// Absolute index of the chapter's last page.
  int get lastPage => firstPage + pages.length - 1;

  /// Sum of the cropped page heights.
  double get contentHeight => pages.fold(0, (h, p) => h + p.height);

  /// Absolute index of the page with text that holds [offset]: the last page with text that starts at or
  /// before it. An offset before any text gives the first page with text; a chapter without text, its
  /// first page.
  int pageForOffset(int offset) {
    // Last index whose firstOffset <= offset (first offsets never decrease).
    var lo = 0, hi = pages.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (pages[mid].firstOffset <= offset) {
        found = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    while (found >= 0 && pages[found].height == 0) {
      found--;
    }
    if (found < 0) {
      found = pages.indexWhere((p) => p.height > 0);
      if (found < 0) found = 0;
    }
    return firstPage + found;
  }

  static const _version = 1;
  static const _header = 1 + 4 * 3;
  static const _perPage = 4 + 8 * 2;

  /// Versioned big-endian blob for `layout_cache.pageOffsetsBlob`: version byte, chapter, firstPage, page
  /// count (int32 each), then per page firstOffset (int32), contentTop and contentBottom (float64).
  Uint8List encode() {
    final data = ByteData(_header + _perPage * pages.length)
      ..setUint8(0, _version)
      ..setInt32(1, chapter)
      ..setInt32(5, firstPage)
      ..setInt32(9, pages.length);
    var at = _header;
    for (final p in pages) {
      data
        ..setInt32(at, p.firstOffset)
        ..setFloat64(at + 4, p.contentTop)
        ..setFloat64(at + 12, p.contentBottom);
      at += _perPage;
    }
    return data.buffer.asUint8List();
  }

  /// Throws [FormatException] for another version or a blob of the wrong length.
  static ChapterPages decode(Uint8List bytes) {
    if (bytes.length < _header) {
      throw const FormatException('page-offset blob too short');
    }
    final data = ByteData.sublistView(bytes);
    final version = data.getUint8(0);
    if (version != _version) {
      throw FormatException('page-offset blob version $version');
    }
    final count = data.getInt32(9);
    if (count < 0 || bytes.length != _header + _perPage * count) {
      throw const FormatException('page-offset blob has the wrong length');
    }
    return ChapterPages(
      chapter: data.getInt32(1),
      firstPage: data.getInt32(5),
      pages: [
        for (var at = _header; at < bytes.length; at += _perPage)
          PageExtent(
            firstOffset: data.getInt32(at),
            contentTop: data.getFloat64(at + 4),
            contentBottom: data.getFloat64(at + 12),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! ChapterPages ||
        other.chapter != chapter ||
        other.firstPage != firstPage ||
        other.pages.length != pages.length) {
      return false;
    }
    for (var i = 0; i < pages.length; i++) {
      if (other.pages[i] != pages[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(chapter, firstPage, Object.hashAll(pages));

  @override
  String toString() =>
      'ChapterPages(chapter: $chapter, firstPage: $firstPage, pages: ${pages.length})';
}

/// A book the app knows (DESIGN §11 `books`).
final class Book {
  const Book({
    required this.id,
    required this.partialHash,
    required this.format,
    required this.addedAt,
    this.title,
    this.author,
    this.lastOpenedAt,
    this.shelfPath,
    this.coverPath,
    this.dominantColor,
    this.hasTextLayer = true,
  });

  /// UUIDv7, assigned when the book is first seen.
  final String id;
  final String partialHash;
  final BookFormat format;
  final String? title;
  final String? author;
  final DateTime addedAt;
  final DateTime? lastOpenedAt;

  /// The folder the file sits in, relative to its watched root, `/`-separated; `''` directly in the root; null for
  /// a book opened with the picker.
  final String? shelfPath;

  /// The cover's file name inside the covers directory (`<partialHash>.jpg`, ADR 0012), never an absolute path.
  final String? coverPath;

  /// The cover's main colour as ARGB; null when unknown.
  final int? dominantColor;
  final bool hasTextLayer;

  @override
  bool operator ==(Object other) =>
      other is Book &&
      other.id == id &&
      other.partialHash == partialHash &&
      other.format == format &&
      other.title == title &&
      other.author == author &&
      other.addedAt == addedAt &&
      other.lastOpenedAt == lastOpenedAt &&
      other.shelfPath == shelfPath &&
      other.coverPath == coverPath &&
      other.dominantColor == dominantColor &&
      other.hasTextLayer == hasTextLayer;

  @override
  int get hashCode => Object.hash(
    id,
    partialHash,
    format,
    title,
    author,
    addedAt,
    lastOpenedAt,
    shelfPath,
    coverPath,
    dominantColor,
    hasTextLayer,
  );

  @override
  String toString() => 'Book($id, $format, $title)';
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

  @override
  bool operator ==(Object other) =>
      other is BookProgress &&
      other.anchor == anchor &&
      other.percent == percent &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(anchor, percent, updatedAt);

  @override
  String toString() => 'BookProgress($anchor, $percent)';
}
