# Module: domain

**Status:** FINAL for core types (Phase 1–2); extended per phase · **Path:** `packages/domain/` · **Depends on:** nothing (pure Dart)

## Responsibility
Entities, value types, anchors, HLC, merge rules, stats maths, layout signature. No Flutter, no IO, no FFI.

## Core types (Phase 1)
```dart
enum BookFormat { pdf, epub, mobi, fb2, xps, cbz, image, txt, unknown }
final class DocInfo { BookFormat format; bool reflowable; int chapterCount; int pageCount; bool hasTextLayer; String? title; String? author; }
final class LayoutParams { double pageWidthPt, pageHeightPt, fontSizePt; String? userCss; }
final class Location { int chapter; int pageInChapter; }
final class TileRequest { int page; double scale; int x, y, w, h; bool invertText; int backgroundRgba; }
final class Glyph { int codeUnit; int chapter; int offset; Rect box; }
final class PageText { List<Glyph> glyphs; List<Rect> imageBlocks; }
final class OutlineItem { int level; String title; Anchor target; }
final class SearchHit { int chapter; int start; int end; }

final class Anchor implements Comparable<Anchor> { String bookId; int chapter; int offset; }
final class TextRange { Anchor start, end; String? quote, prefix, suffix; }
String layoutSignature({required String fontFamily, required double fontSize, required double width,
                        required double height, required double lineSpacing, required double margins, required String themeCss});
String partialHash(/* size + first/last 64 KB bytes */);   // sha256 hex
```
(`Rect` here is a tiny domain value type, not `dart:ui`.)

## Phase 3 additions (FINAL)
```dart
enum ReadingMode { scroll, paged }
enum FixedFit { width, page }
final class ReaderPrefs { ReadingMode mode; String themeId, lightThemeId, darkThemeId, fontId;
                          double sizePt, lineHeight, marginPt; FixedFit fit;
                          static const defaults; copyWith(...); Map<String, Object?> toJson(); static ReaderPrefs fromJson(Map); }
final class PageExtent { int firstOffset; double contentTop, contentBottom; double get height; }  // empty page: top == bottom
final class ChapterPages { int chapter; int firstPage; List<PageExtent> pages; int get lastPage;
                           double get contentHeight;               // sum of cropped heights
                           int pageForOffset(int offset);          // binary search, absolute page index
                           Uint8List encode(); static ChapterPages decode(Uint8List bytes); }  // versioned blob
final class Book { String id; String partialHash; BookFormat format; String? title, author;
                   DateTime addedAt; DateTime? lastOpenedAt; }
final class BookProgress { Anchor anchor; double percent; DateTime updatedAt; }
```
- `layoutSignature` takes `required double height` (proposal 303, applied by T303; encoding tag `ls2`).
- IDs (`fontId`, `themeId`) are design_system's stable ids; domain does not know fonts or colours.

## Later additions (by phase)
- Phase 4: `Book` gains library fields (shelfPath, coverPath, dominantColor, hasTextLayer) by proposal.
- Phase 5: `Annotation`, `AnnotationKind`.  Phase 7: `ReadingSession`, `ReadingSpeed`, `remainingTime()`.
- Phase 8: `Hlc`, `Op`, `merge()` rules (property-tested: commutative, idempotent).
