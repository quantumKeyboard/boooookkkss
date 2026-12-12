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
                        required double lineSpacing, required double margins, required String themeCss});
String partialHash(/* size + first/last 64 KB bytes */);   // sha256 hex
```
(`Rect` here is a tiny domain value type, not `dart:ui`.)

## Later additions (by phase)
- Phase 5: `Annotation`, `AnnotationKind`.  Phase 7: `ReadingSession`, `ReadingSpeed`, `remainingTime()`.
- Phase 8: `Hlc`, `Op`, `merge()` rules (property-tested: commutative, idempotent).
