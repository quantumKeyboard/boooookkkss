# Module: annotations

**Status:** FINAL (Phase 5; frozen 2026-12-15 during the overnight session without the owner's review: the owner may
reopen any interface at M5) · **Paths:** `packages/annotations/` (pure Dart: Markdown export), `app/lib/features/annotations/`
(selection, highlight painting, sheets, export/auto-sync), plus additions to `domain` and `data` (below).
**Depends on:** domain, data, reader_ffi, design_system, reader (app feature)

## Responsibility
Highlights (with a colour), notes (a highlight with text), and bookmarks, stored as text anchors (ADR 0004, DESIGN §8), so
they stay on the same text in every layout (font, size, margins, line spacing, theme, window size). Lists that jump to
them. One Markdown file per book, written on demand and, when auto-sync is on, within 5 s of every change.

## Anchors
- An annotation's range is a `TextRange` of two anchors `(bookId, chapter, offset)`: `offset` is a UTF-16 offset in the
  **chapter text** (docs/modules/libreader.md, "Text"); `start` inclusive, `end` exclusive. Fixed-layout books:
  `chapter` = page index. A range may cross chapters (`start.chapter < end.chapter`).
- A bookmark is a point: `start == end` = the anchor at the top of the screen when it was made.
- Every range stores `quote` (the chapter text of the range, capped at 1,000 code units for long ranges, and for a
  bookmark the 64 units after it), `prefix` and `suffix` (32 code units each, cut at the chapter's edges).
- Drawing: a glyph from `BookDocument.pageText` is inside a range when `start <= (glyph.chapter, glyph.offset) < end`.
  This is the same mapping search hits use, so relayout needs no stored geometry.
- **Verification and re-anchoring** (ADR 0004's fallback): when the reader first loads a chapter's annotations it compares each
  range's `quote` with the chapter text at its offsets. Equal (whitespace-insensitive) → kept. Different → `reanchor()`
  searches the chapter (then the neighbouring chapters) for the quote, scoring candidates by prefix/suffix agreement and
  distance from the old offset; a found range is written back (same id), a lost one is kept unchanged and marked
  `orphaned` in the lists (never deleted). This covers a changed book file, a different MuPDF build or fonts and a chapter-text definition change.

## domain additions (Phase 5)
```dart
enum AnnotationKind { highlight, note, bookmark }                  // stored by name
enum HighlightColor { yellow, green, blue, pink, purple }          // stored by name; design_system maps them to paint
final class Annotation {
  String id; String bookId; AnnotationKind kind; TextRange range;
  HighlightColor color;        // bookmarks: yellow, unused
  String? note;                // AnnotationKind.note only (empty/blank note → kind highlight)
  DateTime createdAt, updatedAt;
  bool get isPoint;            // range.start == range.end
  bool covers(int chapter, int offset);   // start <= (chapter, offset) < end
  bool touchesChapter(int chapter);       // start.chapter <= chapter <= end.chapter
  Annotation copyWith({...});
}
/// Context for a range [start, end) of [chapterText] (offsets in one chapter): quote, prefix, suffix as above.
TextRange rangeWithContext({required String bookId, required int chapter, required int start, required int end,
                            required String chapterText});
/// Where [range]'s quote sits in [chapterText] of [chapter]; null when not found. Pure, property-tested.
({int start, int end})? reanchor(TextRange range, {required int chapter, required String chapterText});
bool quoteMatches(TextRange range, String textAtRange);   // whitespace-insensitive equality
```

## data additions (Phase 5): no schema change
The `annotations` table of schema v1 already has every column (`kind`, `chapter`, `startOffset`, `endChapter`, `endOffset`,
`quote`, `prefix`, `suffix`, `note`, `color`, `createdAt`, and the synced `id/hlc/deleted/deviceId`). `updatedAt` is the
`hlc` column's physical time (stored as the millisecond string; there is no HLC now that sync is dropped, ADR 0014).
```dart
// AppDatabase gains:  AnnotationsRepo get annotations;
abstract interface class AnnotationsRepo {
  Future<Annotation> add({required String bookId, required AnnotationKind kind, required TextRange range,
                          HighlightColor color = HighlightColor.yellow, String? note});   // UUIDv7, createdAt now
  Future<void> update(Annotation a);              // colour, note, kind, range; updatedAt now
  Future<void> delete(String id);                 // tombstone (deleted = 1)
  /// Annotations whose range touches [chapter] (start.chapter <= chapter <= end.chapter), by start. Lazy per chapter
  /// (DESIGN §8.3 rule 4, index annotations_by_chapter).
  Stream<List<Annotation>> watchChapter(String bookId, int chapter);
  Stream<List<Annotation>> watchBook(String bookId);   // by start, then createdAt
  /// Every live annotation of every book, newest (updatedAt) first. Added in Phase 6 for the Vault's Notes view
  /// (owner request at M5; docs/modules/dictionary.md).
  Stream<List<Annotation>> watchAll();
  /// The id of every book whose annotations changed (add, update, delete), for auto-sync.
  Stream<String> get changes;
}
```
Every write goes through `OpSink` (a no-op now that sync is dropped, ADR 0014). Phase 6 moves exports under `Books/` of one notes folder and renames the settings
keys to `notes.folder` / `notes.autoSync` (old keys read once as a fallback; docs/modules/dictionary.md, "The notes folder").
Phase 5 settings keys: `annotations.exportFolder` (path or SAF tree URI),
`annotations.autoSync` (`'true'`/`'false'`).

## packages/annotations (pure Dart, no IO)
```dart
final class ExportBook { String id, title; String? author; List<String> tags; DateTime? addedAt; BookFormat format; }
/// Where an annotation is, for people: the outline entry at or before it ("Chapter 3") and, for fixed layout, "p. N".
typedef LocationLabel = String Function(Anchor anchor);
/// One Markdown document: YAML frontmatter (title, author, tags, book_id, exported, highlights, notes, bookmarks), then
/// sections in reading order: each highlight as a `>` quote block with its colour, its note under it, and its location.
String renderMarkdown(ExportBook book, List<Annotation> annotations, {required LocationLabel location, required DateTime now});
/// The file name for a book: its title (and author when two books share it), made safe for Windows/Android/Obsidian.
String exportFileName(ExportBook book, {Set<String> taken = const {}});
/// Quote text for people: chapter-text separators kept as written, except a ' ' between two characters of scripts written
/// without spaces (Han, Hiragana, Katakana) is dropped (U+200B becomes ' ' in chapter text: DESIGN note, Phase 5 note 4).
String displayQuote(String quote);
```

## app (features/annotations)
- Selection: desktop = mouse drag (and shift-click to extend); touch = long press on a word, drag to extend, two handles to
  adjust. Works in scroll and paged mode, reflowable and fixed layout, across pages and chapters. Escape / tap elsewhere clears.
- Selection toolbar (theme `surface`, no teal, no gradients): five colour dots · Note · Copy. Tapping a highlight opens the
  same toolbar for it with Delete. Notes are written in a reader sheet. A note shows a small marker after its last glyph.
- Bookmarks: the reader sheet's action row gains **Bookmark** (Ctrl+D on desktop) which toggles a bookmark at the top of the
  screen; a page that holds a bookmark shows a small bookmark mark (theme text, dimmed) at its top-right.
- **Notes & highlights** sheet (reader sheet action row; book detail's "Notes ›" / "Highlights ›" rows): All · Highlights ·
  Notes · Bookmarks, in reading order, each row the quote, the note and the location; tap → the reader goes there.
  It also holds **Export…** and the **Auto-sync** switch.
- Export: picks a folder once (Windows: `file_selector`; Android: a SAF tree grant written through the platform channel);
  writes `<file name>.md`. Auto-sync: listens to `AnnotationsRepo.changes`, debounces 1 s per book, renders and writes the
  file off the UI isolate (write to a temp file, then rename). Failures are shown once in the sheet, never thrown.

## Rules
- No page numbers stored, ever. No FFI or file IO on the UI isolate. Colours from design_system (`ReaderHighlights`).
- Teal stays out of highlights (it belongs to vocab underlines, Phase 6).

## Tests
Domain property tests (re-anchoring finds a quote moved anywhere in a random text; context capture at chapter edges);
repo tests in memory; Markdown snapshot tests; widget tests with the fake `BookDocument`; a relayout test that a highlight's
glyphs spell its quote at several font sizes, margins and themes on an EPUB, a PDF and a one-chapter book; integration
tests on Windows and the emulator (select → highlight → note → reopen → relayout → bookmark → export).
