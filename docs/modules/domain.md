# Module: domain

**Status:** FINAL (core + Phase 3 to Phase 7 types); extended per phase · **Path:** `packages/domain/` · **Depends on:** nothing (pure Dart)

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

## Phase 4 additions (FINAL)
```dart
// Book gains (all optional in the constructor, so Phase 3 call sites keep compiling):
//   String? shelfPath;      // folder relative to its watched root, '/' separators; '' = directly in the root; null = not from a root
//   String? coverPath;      // file name inside the covers directory (<partialHash>.jpg), never absolute (ADR 0012)
//   int? dominantColor;     // ARGB, null when unknown
//   bool hasTextLayer;      // default true
enum RootKind { folder, saf }
final class WatchedRoot { String id; RootKind kind; String path; String? uri; String displayName; DateTime addedAt; }
enum BookPresence { local, cloud, downloading }

/// A shelf as shown: one folder of one root that holds books.
final class ShelfKey { String rootId; String shelfPath; String rootName; }   // value equality; rootName names the '' shelf
/// Titles for [shelves]: the folder's own name; where two shelves share it, the parent path joined with " / "
/// ("Fiction / Classics"), adding ancestors until unique; the root-level shelf is the root's displayName.
Map<ShelfKey, String> shelfTitles(Iterable<ShelfKey> shelves);
int compareShelfTitles(String a, String b);          // case-insensitive, then case-sensitive, so the order is total

final class LibraryEntry { Book book; BookPresence presence; double? percent; DateTime? lastReadAt;
                           String? rootId; Set<String> tagIds, collectionIds; }
final class Collection { String id; String name; }  final class Tag { String id; String name; }
```
Nothing here knows paths of files on disk beyond `WatchedRoot.path`; `Book` keeps no absolute path.

## Phase 5 additions (FINAL)
`AnnotationKind`, `HighlightColor`, `Annotation`, `rangeWithContext`, `reanchor`, `quoteMatches`: the contract is in
docs/modules/annotations.md ("domain additions").

## Phase 6 additions (FINAL)
`VocabCard`, `VocabSnapshot`, `VocabSense`: the contract is in docs/modules/dictionary.md ("domain additions").

## Phase 7 additions (FINAL)
`ReadingSession`, `mergeSessions`, `ChapterLengths`, `SessionTracker`, `ReadingSpeed`, `estimateSpeed`, `remainingTime`, `DayKey`,
`StatsSummary`, `computeStats`: the contract is in docs/modules/stats.md ("domain additions").

## Later additions (by phase)
- Phase 8: `Hlc`, `Op`, `merge()` rules (property-tested: commutative, idempotent).
