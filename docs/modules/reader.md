# Module: reader (app feature)

**Status:** FINAL (Phase 3) · **Path:** `app/lib/features/reader/` · **Depends on:** reader_ffi, domain, data,
design_system

## Responsibility
The reading screen: open a book, lay it out, show it as continuous scroll (default) or paged, keep the position as an
`Anchor`, and offer typography/themes, TOC, search and go-to. Selection, highlights and vocab underlines are Phase 5/6.

## Public surface (contract inside `app/`)
```dart
// Route: '/read/:bookId' (full screen, outside the shell). openReader(context, bookId).
final readerEngineProvider = FutureProvider<ReaderEngine>(...);  // started once; registers the bundled reader fonts
final appDatabaseProvider  = FutureProvider<AppDatabase>(...);

/// Opens a picked file: copies it into app storage on Android, computes partialHash, BooksRepo.ensureOpened.
abstract interface class BookOpener { Future<Book> openFile(String path); }

final readerControllerProvider = AsyncNotifierProvider.family<ReaderController, ReaderState, String /*bookId*/>(...);

abstract class ReaderController {
  Future<void> setPrefs(ReaderPrefs prefs);   // relayout if needed, keep the anchor on screen, persist (book + defaults)
  Future<void> goTo(Anchor anchor);           // TOC, search hit, go-to
  Future<void> goToPercent(double percent);
  void reportPosition(Anchor topOfScreen);    // from the views; saved debounced (1 s), and on pause/close
  void toggleChrome();
}

final class ReaderState {                     // immutable
  Book book; DocInfo info; ReaderPrefs prefs; int pageCount; String signature;
  Anchor position; bool chromeVisible; SearchHit? highlightedHit;
}

/// Page index <-> chapter tables (ADR 0009), lazily per chapter, cached in LayoutCacheRepo by signature.
abstract interface class PageGeometry {
  Future<ChapterPages> chapter(int chapter);
  Future<({int page, double y})> locate(Anchor anchor);   // y = points from the cropped page top
  Future<Anchor> anchorAt(int page, double y);
}

/// MB-capped LRU of decoded tiles (desktop 150 MB, Android 100 MB; Android flushes on AppLifecycleState.paused).
abstract interface class TileCache {
  ui.Image? get(TileKey key); void put(TileKey key, ui.Image image); int get bytes; void clear();
}
```

## Rules
- Reflowable: `lr_layout` at the viewport size (ADR 0009). One layout serves scroll and paged mode. Scroll stacks pages
  cropped to `[contentTop, contentBottom]`; pages with no content are skipped. Fixed layout: pages scaled to fit
  width (or fit page), chapter = page.
- Tiles ≈ 512 px tall, prefetch ±1 viewport, cancelled when they leave the prefetch range.
- The anchor on screen is the first glyph at or below the top of the viewport. Changing prefs/window size relays out
  and puts the same anchor back at the top.
- Dark themes on fixed-layout pages render with `invertText` (images kept). Reflowable pages get the theme by CSS.
- `.txt` books are refused (ADR 0011).
- No FFI or file IO on the UI isolate; no raw colours or fonts (use design_system).

## Additions after M7 (owner-approved, additive)
- **Jump trail (T718).** `ReaderController.goTo` remembers the position it leaves when the jump is long (another chapter
  or page, or more than 3,000 characters); `goBack()` returns to it, `canGoBack` says whether it can, and
  `ReaderState.trailDepth` (up to 20) drives the "Back to where you were" chip. Anchors are layout-independent, so
  a relayout keeps the trail.
- **Mouse (T717).** Right click = next page, Shift+right click or the Back button = previous page; a left click
  toggles the chrome in the middle third only (the side thirds still turn pages for touch and stylus). The rules are
  the pure functions in `reader/reader_tap.dart`.

## Tests
Widget tests with a fake `BookDocument`; unit tests for `PageGeometry` and `TileCache`; the cropped-heights test
(sum of cropped page heights of P&P chapter 11 = its content height, ADR 0009); `integration_test` on Windows and the
Android emulator (open, page text, search, reopen-by-path, position restore); timings of open-to-first-page and first
tile on both.

## Auto-scroll (addendum, owner-approved after M7, tickets T733-T740)
App-internal and additive; nothing in the engine or the package API changes. `AutoScrollState` (`reader/auto_scroll.dart`)
is a pure value: seven speed steps (0.25 to 3x of one line per two seconds, scaled by font size and line height),
pause on pointer, wheel or key input and resume 1.5 s after the last one, hold while the chrome, a sheet or a selection
is open, stop at the end of the book and after 10 minutes without real input. `autoScrollProvider(bookId)` owns it with a
clock; `ReaderNavigation` gains `canAutoScroll` (the scroll view can; the paged view cannot yet), and the scroll view
drives it with a `Ticker` calling `jumpTo(offset + v * dt)`. Auto-scroll's own movement is not input; it counts as
reading time only until the 10-minute stop.
