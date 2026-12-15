# Module: library + book detail (app features)

**Status:** FINAL (Phase 4) · **Path:** `app/lib/features/library/`, `app/lib/features/detail/` ·
**Depends on:** domain, data, indexer, design_system, reader (to open a book)

## Responsibility
Where the library's folders are chosen (watched roots), the Library screen (sections, shelves, collections, tags),
the pull-out interaction, and the book detail screen. The indexer fills the database; these widgets only read it
(streams) and write roots, collections and tags.

## Watched roots
- Desktop: **+ → Add folder** opens the directory picker; the root is `kind: folder`, `path` = the chosen folder.
- Android: **+ → Add folder** starts the Storage Access Framework tree picker
  (`ACTION_OPEN_DOCUMENT_TREE`), takes a **persistable** read grant, and stores the root as `kind: saf`, `uri` = the
  tree URI, `path` = the **mirror directory** `<appSupport>/saf/<rootId>/`. A native `SafMirror` (Kotlin, platform
  channel `boooookkkss/saf`) copies every supported file of the tree into the mirror (same relative layout), skips
  files whose size and modified time are unchanged, and deletes mirror files that left the tree. The indexer then
  scans the mirror like any folder. **Books are always opened from the mirror copy** (a stable app-private path),
  never from a SAF fd or a cache path (libreader reopens reflowable books by path; a vanished path makes `pageText`
  fail with `LR_E_INTERNAL`). The mirror is re-synced on start, on resume and after "Add folder".
- Books opened with **Open a book…** (the picker, Phase 3) are not in a root: `book_files.rootId` is null and their
  `shelfPath` is null. They appear in Currently Reading and in a shelf named "Opened files".
- Removing a root deletes its `watched_roots` row (and on Android its mirror and persisted grant) and turns its
  books' `book_files` to `presence = cloud`. It deletes no user file. **"Remove from this device" for a single book
  is Phase 8** (it needs the cloud copy); until then a missing file shows as cloud-only.

## Public API (contract)
```dart
// providers (app/lib/features/library/library_providers.dart)
final watchedRootsProvider = StreamProvider<List<WatchedRoot>>(...);
final libraryEntriesProvider = StreamProvider<List<LibraryEntry>>(...);   // every book with progress, presence, tags
final bookEntryProvider = Provider.autoDispose.family<LibraryEntry?, String>(...);  // detail: one entry by book id
final shelvesProvider = Provider<List<ShelfView>>(...);                   // derived, titles disambiguated, sorted
final libraryFilterProvider = NotifierProvider<LibraryFilter, LibraryFilterState>(...);  // shelf | tag | collection
final libraryIndexerProvider = FutureProvider<LibraryIndexer>(...);
final coverImageProvider = Provider.family<ImageProvider?, String?>(...);  // keyed by Book.coverPath: FileImage(<coversDir>/<coverPath>)

abstract interface class FolderSource {            // the platform part of "Add folder" (fakes in tests)
  Future<WatchedRoot?> pick();                     // null when cancelled
  Future<void> sync(WatchedRoot root);             // Android: mirror the tree; desktop: no-op
  Future<void> release(WatchedRoot root);          // Android: drop the grant and the mirror
}

// widgets
class LibraryScreen extends ConsumerStatefulWidget {}                      // route /library; the filter lives in libraryFilterProvider
class PullOutCover extends StatefulWidget {
  const PullOutCover({required Widget Function(BuildContext, bool lifted) builder, required VoidCallback onOpen,
                      Duration holdDuration = const Duration(milliseconds: 1300), VoidCallback? onLongPressMenu});
}
class BookDetailScreen extends ConsumerWidget {}                           // route /book/:bookId
```

## Library screen (VISUAL_SPEC §5.2)
- Sections: **Currently Reading** (books with `0 < percent < 1`, most recently read first), then one section per
  shelf in `shelfSortKey` order (title, case-insensitive); books of a root's top folder form the section named after
  the root. A book appears in its shelf section and, if in progress, in Currently Reading too.
- A tag or collection filter (chips under the top bar) narrows every section to its books; "Currently Reading" is
  filtered too. A shelf filter (sidebar row) shows that one section; choosing the same row again clears it.
- Cover = `CoverCard`; fallback tile when `coverPath == null`; a **cloud-only** book is dimmed with a cloud badge and
  its tap opens the detail, which says "Not on this device" instead of Continue. Grid columns per VISUAL_SPEC.
- Windows: the sidebar's shelf rows come from `shelvesProvider` (count = books in the shelf).
- Empty library: the "NO BOOKS YET" state with an **Add books** button (opens Add folder).

## Pull-out (DESIGN §4.2, F-LIB-04)
`PullOutCover` wraps the cover. **Mouse:** hovering for `holdDuration` (1.3 s) lifts the cover (`lifted = true`);
leaving the cover cancels (lifted false, timer reset). **Touch:** pressing and holding for `holdDuration` lifts the
cover and fires `HapticFeedback.lightImpact()`; releasing without moving lowers it and shows the menu; **dragging after the pull**
(pointer moves > 16 dp while lifted) calls `onOpen`; **letting go of a pulled cover without dragging** (the long press) and a right click call `onMenu`. A short tap at any time calls `onOpen` (it is a tap, not a pull).
Reduce-motion: the lift is instant (the card's own animation). Timers are cancelled on dispose; the duration is injectable for tests.

## Book detail (DESIGN §4.3, VISUAL_SPEC §5.3, F-LIB-05)
Hero gradient from `dominantColor` (or `tealDeep`) to `ink`; `Hero` transition from the grid cover (tag
`cover:<bookId>`); Continue opens the reader at the saved position (`openReader`). Sheet: PROGRESS % + gradient
bar + "Not started" / "N % read" (time-remaining text is a placeholder until Phase 7: "Reading time appears after
your first sessions"), WHERE YOU LEFT OFF ("No recap yet"), link rows Notes › / Highlights › / Vocab from this
book › (disabled until Phases 5–6). `…` menu: tags and collections of this book. Never shows a page count before the
book has been laid out (proposal 317).

## Collections and tags (F-LIB-06)
Create/rename/delete a collection; add/remove books (from the detail `…` button and from the grid's long-press /
right-click menu, one sheet: a toggle row per collection, chips per tag, a field to create either); create a tag,
attach/detach tags; filter the library by one tag **or** one collection (chips under the top bar, one at a time; the
chosen chip clears it; deleting the filtered collection clears the filter). Library `…` → **Collections…** renames and
deletes. The filter is app state (`libraryFilterProvider`), not part of the route. Writes go through
`OrganiseActions` (`organiseActionsProvider`; `DbOrganiseActions` over `CollectionsRepo` / `TagsRepo`).

## Removing a book (addendum, owner-approved after M7, ticket T727)
Removing a book from the library tombstones it (see `docs/modules/data.md`); the file on disk is not deleted. The
indexer's rescans skip a tombstoned hash, so a removed book does not come back until the owner opens that file again.

## Tests
Widget tests with fake providers and the shell (phone + desktop sizes); goldens for the grid, the empty state, the
detail screen (Ink, with and without cover); `PullOutCover` with `FakeAsync` (hover 1.3 s, leave cancels, hold,
drag-open, tap); folder-source fakes; integration tests on Windows and the emulator open a generated library.
