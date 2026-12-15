# Plan: reader UX, delete/remove, more stats (pre-Phase 8)

Prepared against `main` @ ea96d9a (M7 accepted). Read-only research, no repo change. Paths relative to
`D:\Projects\booooookssss\boooookkkss`. "FINAL" = frozen contract (needs owner OK or a `harness/proposals/` note).

---------------------------------------------------------------------------------------------------------------------
## (a) Current-state findings

### a1. Reader input, tap zones, back navigation, auto-scroll
- **Tap zones (one place):** `app/lib/features/reader/reader_screen.dart:541-590`. A `GestureDetector.onTapUp` (primary
  button only) first handles shift-extend selection (541-548), clears a selection, opens a tapped highlight or a vocab
  underline, then `third = size.width/3`: middle third = `toggleChrome()`, left third = `page(forward:false)`, right third =
  `page(forward:true)` (581-586). It does **not** distinguish mouse from touch, so on Windows a left click on the right third
  turns the page, and a plain click that only meant to clear a selection near an edge can also turn it (selection is cleared
  first and returns, so mostly safe).
- **Right click does nothing in the reader.** Only `library/pull_out_cover.dart:95` (right click = cover menu) uses the secondary
  button. `annotations/selection_layer.dart:90` ignores non-primary mouse presses for double-click; `:136` the drag-select
  recogniser is mouse-only, `:145` the long-press one is touch/stylus only. Paged view swipes only for touch/stylus/trackpad
  (`paged_reader_view.dart:271-276`), so a mouse never drags pages.
- **Keys** (`reader_screen.dart:451-505`): Ctrl+C copy, Ctrl+F search, Ctrl+D bookmark, Ctrl+G go-to, Esc (clears selection, else
  hides chrome, else **closes the reader**), PgDn/Space/PgUp = `page`, arrows = `step` (10 % of viewport in scroll mode; one page
  in paged mode). No Home/End, no font-size keys, no Alt+Left.
- **Back / leaving the reader:** `_close()` (`reader_screen.dart:437`) = `context.pop()` or `go('/')`. Wired to the header `×`
  (`reader_header.dart:57`, key `reader.close`) and Esc. The header exists only while chrome is visible
  (`ReaderState.chromeVisible` defaults false, `reader_controller.dart:70`), i.e. after a middle-third tap. There is no
  `PopScope`; Android system back/gesture just pops the route (works, and pops an open sheet first). DESIGN §6.5 / VISUAL_SPEC
  §5.5 say the header has "only two icons (`A`, `×`)" (FINAL).
- **No jump history.** `ReaderController.goTo` (`reader_controller.dart:269`) overwrites `_position` and bumps `jump.seq`; callers are
  TOC (`reader_screen.dart:_openToc`), search (`goToHit`), go-to sheet, notes sheet, and "open in book" from the Vault
  (`vault/open_in_book.dart`, via `readerStartProvider`). Nothing remembers where you came from. There is no link-following
  (grep for link/uri in `features/reader` and `reader_ffi/engine.dart` finds none), so "back after a link" does not arise yet.
- **No auto-scroll anywhere.** `ScrollReaderViewState._scrollBy` (`scroll_reader_view.dart:353`) is only used by `page`/`step`
  (animateTo, 120 ms). Scrolling already hides chrome (`scroll_reader_view.dart:300`) and reports the anchor 150 ms later.
- **No keep-screen-on.** grep for wakelock / `SystemChrome` / `keepScreenOn` in `app/lib` and `app/pubspec.yaml`: nothing.
  `app/android/.../MainActivity.kt` exists (the SAF channel `boooookkkss/saf` lives there).
- **Session timer interaction:** `SessionTracker.position()` (`packages/domain/lib/src/session_tracker.dart`) counts a *changed
  anchor* as input, so an auto-scroll that moves the anchor keeps the 120 s idle timer alive forever (until the 30-min break never
  triggers). Needs a rule (see item B-auto).
- Existing tests touching tap zones (all use touch `tapAt`, so a mouse-only change will not break them):
  `app/test/features/reader/paged_mode_test.dart:81,93`, `reader_chrome_test.dart:22-29`, `reader_sheet_test.dart:15`,
  `toc_test.dart:11`, `search_test.dart:18`, `stale_layout_test.dart:25`.

### a2. Delete / remove paths (what exists, what is missing)
| Thing | Exists today | Missing |
|---|---|---|
| **Book** | Nothing. `BooksRepo` (`packages/data/lib/src/repos.dart:5-22`) has no remove. A vanished file only becomes `presence=cloud` (`LibraryRepo.markGone`). `books.deleted` column exists (synced-table mixin) and is filtered by `watchEntries` (`library_impl.dart:249`), but **`upsertIndexed` (`:163`) and `touchFile` (`:229`) force `deleted=false`**, and `ensureOpened` (`repos_impl.dart:57`) also does, so a rescan would resurrect a tombstoned book. | Everything: UI, repo method, indexer rule, derived-data cleanup, undo. |
| **Watched folder** | `LibraryActions.removeRoot` (`library_providers.dart:221`) via trash icon in Library `…` > Folders (`library_screen.dart:512`): no confirmation; books go `presence=cloud`, rows stay (ghost "not on this device" books). | Confirm; option to also remove its books. |
| **Annotation / bookmark** | Tombstone `AnnotationsRepo.delete` (`annotations_impl.dart:157`); UI: selection-toolbar "Delete" on a tapped highlight (`selection_toolbar.dart:180`), bookmark toggle (sheet "Remove bookmark"). | No confirm, no undo, **no delete from the Notes sheet or the Vault Notes view**; no bulk delete per book. |
| **Vocab word** | Tombstone `VocabRepo.delete` (`vocab_impl.dart:170`); Vault swipe-left (`vault_screen.dart:165-168`, hides at once, writes at once) and detail sheet "Remove" (`:321`). | No confirm/undo; no delete in the lookup popup's saved state (check `lookup_content.dart`). |
| **Collection / tag** | `CollectionsRepo.delete`, `TagsRepo.delete` tombstone with links (`library_impl.dart:349,449`); UI only for collections (`organise.dart:249-262`, no confirm). Per-book detach exists. | No tag-delete UI; no confirm/undo. |
| **Reading session** | None. `SessionsRepo` has no delete (`repos.dart:...`), `ReadingSession.deleted` and the merge rule "tombstone wins" exist (`session.dart`, `mergeSessions`), and every reader treats `deleted` rows as dead (`sessions_impl.dart` watch filters). `SessionsRepo.save(s.copyWith(deleted:true))` would already work. Sessions sheet (`stats/sessions_sheet.dart`) is read-only. | UI, convenience method, undo. |
| **Exported notes files** | `ExportTarget.delete(name)` (`annotations/export_target.dart:30`); `vocab_exporter.dart:67` deletes a word's note when its last card goes. | What happens to `Books/<title>.md` when a book is removed, or its last annotation is deleted (verify `annotations/exporter.dart` / `auto_sync.dart`). |
| **Caches** | `LayoutCacheRepo.prune(keep:3)` per book; `book_chapter_lengths` row; cover files by hash; Android picker copies at `<booksDir>/<hash><ext>` (`reader/book_opener.dart` `hashAndPlace`). | Nothing removes any of these for a removed book. |
| **Dictionary DB** | `dictionary_settings.dart:31` remove (Settings). | n/a |
There is **no confirmation dialog and no undo/SnackBar pattern anywhere** except plain `showSnackBar` messages
(`home_screen.dart:49`, `export_footer.dart:252`). No styled dialog/confirm component exists in `packages/design_system`.

### a3. Stats today
- `StatsScreen` (`app/lib/features/stats/stats_screen.dart`): 4 `StatTile`s (streak, week, finished, pages/hour), a "Last 12 months"
  `_Panel` with `HeatmapGrid`, a "Time per book" `_Panel` with `TimeBars` (top 8). `_Panel` is private to that file.
  `statsSummaryProvider` (`stats_providers.dart:50`) = `computeStats(sessions, finishedPercents, now)` over **all live sessions on
  every change** (domain `stats.dart`). `StatsSummary` is FINAL (stats.md).
- Session row = `id, bookId, deviceId, startedAt, endedAt, activeSeconds, charsRead, deleted` (`session.dart`); `ChapterLengths` per book
  gives `total` chars. Progress has `percent` + `updatedAt` (`LibraryEntry.percent/lastReadAt`). Tags/collections ids are on
  `LibraryEntry`. design_system has `StatTile`, `GradientProgressBar`, `HeatmapGrid`, `TimeBars`, `SectionCaps`, `CoverCard`,
  `Pressable`; **no chart, line, segmented-toggle or dialog component**. The only segmented control is private to
  `reader_sheet.dart`; `LibraryChip` (`library/organise.dart:341`) is app-level.
- Heatmap "Books finished" counts live library entries with `percent >= .98`, so removing a finished book would lower it, and time per
  book shows "Unknown book" for a book not in the library (`stats_screen.dart` fallback).

### a4. Contracts and process facts that constrain the plan
- Ticket numbers: `harness/tickets/` has 001-799, **no 8xx yet**, `CURRENT_PHASE = 8`; Phase 8 sync tickets will also want 801+.
  See open question Q0.
- `stats.md` ("Sessions are append-only in spirit: no UI edits them in Phase 7") and `data.md`/`reader.md`/`library.md`/`annotations.md`/
  `design_system.md` are FINAL; every interface addition below is flagged **[CONTRACT+]** (additive, needs owner OK, then a note in the
  module doc). `features.json`: only `passes` may change, so every new feature below is **[NEW FEATURE ID?]**.
- Phase 8 facts (DESIGN §9.3/§9.4): deletes are tombstones; sessions: tombstone wins; "Remove from device" = delete local file + keep
  metadata (cloud-only); permanent cloud delete only in Settings > Cloud storage with a 30-day grace.

---------------------------------------------------------------------------------------------------------------------
## (b) Items by area, prioritised

Sizes: S = under half a day, M = about a day, L = multi-day / multiple tickets.

### Area 1: Reader and app UX

**A1. Mouse navigation (P1, S).**
- Behaviour (Windows/desktop mouse only; touch, stylus, trackpad-tap unchanged): **right click = next page** (anywhere on the page, no zones);
  **Shift+right click or the mouse Back button (X1) = previous page**, Forward button (X2) = next; **left click = clear selection / open
  highlight / open vocab underline / else toggle chrome, anywhere** (zones are meaningless once left click no longer turns pages). Left-drag still
  selects, double click still looks up. Wheel still scrolls. Touch keeps thirds (left = back, centre = chrome, right = next).
- Files: `reader_screen.dart` (split the `onTapUp` body: check `d.kind == PointerDeviceKind.mouse`; add `onSecondaryTapUp` and a
  `Listener.onPointerDown` branch for `kBackMouseButton`/`kForwardMouseButton`), maybe extract the tap decision into a small pure
  function `readerTapAction(kind, buttons, x, width)` (testable) in `reader/reader_tap.dart`.
- Data/contract: none. Context menu: Flutter desktop shows none by default; confirm no `ContextMenuRegion`/`SelectionArea` swallows it.
- Tests: widget tests with `TestPointer(…, PointerDeviceKind.mouse)` + `kSecondaryButton` in scroll and paged mode (next page, shift = previous,
  left click toggles chrome even in side thirds, right click while a selection exists does not clear it and still pages? decide: right click
  never clears selection); keep existing touch tests green; integration test on Windows (pointer sim) optional.

**A2. "Back to where I was" after a jump + visible way out (P1, M).**
- Behaviour: every jump (TOC, search hit, go-to, notes/highlight pick, Vault "open in book", bookmark) pushes the previous top-of-screen anchor on a
  per-reader **jump trail** (only when the jump moves more than about one screen, or crosses a chapter, so tiny hops do not clutter). After a jump a
  small theme-surface chip "Back to where you were" (no teal, fade only, auto-hides after about 8 s or on the next scroll beyond one screen) appears at the
  bottom; tap = return and pop the trail. Also **Alt+Left** and the mouse Back button (when a trail exists; otherwise Back = previous page per A1... decide
  in Q4), and a "Back" entry in the reader sheet action row while a trail exists. Reduce-motion respected.
- Leaving the reader: keep `×` (Close book) and Esc/Android back as they are; add (a) **desktop: hover the top edge (56 px) to reveal the header**
  (so `×` is reachable without a click toggling chrome), (b) a caption under the title in the chrome header: "34 % · 2 h 10 min left" using existing
  `bookProgressProvider` + `bookRemainingProvider` (S, no new data), (c) optional **back arrow instead of/in addition to `×`** only if the owner lifts
  DESIGN §6.5 "only two icons" (Q4; default: keep `×`, relabel tooltip "Close book" is already there).
- Files: `reader_controller.dart` (`List<Anchor> _trail`, `goBack()`, push in `goTo`; **[CONTRACT+]** `ReaderController` is in FINAL reader.md: additive
  `goBack()` / `canGoBack`), `reader_screen.dart` (chip, key, hover region, `_sheetActions`), new `reader/jump_back_chip.dart`, `reader_header.dart` (caption).
  `ReaderState` gets `trailDepth` (copyWith).
- Tests: controller unit test (push threshold, pop order, trail cleared on relayout? **no**: anchors are layout-independent), widget test chip appears after TOC
  pick, tap returns to the old anchor, Alt+Left; header hover test (mouse hover region); golden of the chip in Ink and Paper (reader themes).

**A3. Auto-scroll (P1, L = 5 tickets).**
- Behaviour: start/stop from the reader sheet action row ("Auto-scroll"), the shortcut **Ctrl+Space**, and a floating HUD while active:
  `[ - ]  speed label  [ + ]  [ pause/stop ]` (theme `surface` pill, theme text, no teal, no gradient; fades after 3 s, returns on any pointer move/tap).
  Speed = 7 steps (0.25x ... 3x of a base speed of about 1 line per 2 s scaled by font size and line height, expressed to the user as "Slow ... Fast"
  and, once a measured reading speed exists, a "Match my pace" preset using `estimateSpeed` chars/s). While active, **Up/Down arrows change speed**, Esc stops.
  **Pause on input:** touch down / mouse press / wheel / key / selection start pauses immediately; it **resumes 1.5 s after the last input** (touch release) unless
  the chrome or a sheet is open (then it stays paused until closed) or the user tapped the HUD stop. Stops by itself at the end of the book and after **10 min
  without any real pointer/key input** (so a forgotten auto-scroll cannot invent hours of "reading"; constant, unit-tested). Scroll mode: a `Ticker` calling
  `jumpTo(offset + v*dt)` (never `animateTo` per frame). Paged mode: auto page-turn every T seconds (T from the speed steps; **defer to A3d**).
  Fixed-layout (PDF) works in scroll mode the same way.
- Keep-awake: the screen must not sleep while it runs (Android especially; Windows display sleep too). **No dependency exists.** Recommended: `wakelock_plus`
  (fluttercommunity, maintained; **must go through the `dependency-vetting` skill and be noted in the ticket PROGRESS entry; owner OK needed, Q5**). Fallback with
  no dependency: a method on the existing Android MainActivity channel (`FLAG_KEEP_SCREEN_ON`) and nothing on Windows.
- Persistence: speed stored under a new settings key (a plain string constant in app, `reader.autoScroll`), not in `ReaderPrefs` (domain, FINAL) to avoid a contract
  change; "paused by touch" and "stops at end" are runtime only.
- Session recorder: auto-scroll movement is a changed anchor, so it **would** count as input forever. Decision (Q6, default): it counts as reading while it runs,
  bounded by the 10-min no-real-input stop above, so sessions stay honest and no `SessionTracker` change is needed. Alternative: add `position(..., synthetic: true)`
  to the tracker (**[CONTRACT+]** stats.md FINAL) so auto-scroll does not extend idle credit.
- Files: new `reader/auto_scroll.dart` (pure `AutoScrollState` state machine + `AutoScrollController` notifier, all times injected), `scroll_reader_view.dart`
  (Ticker, implements new `ReaderNavigation.autoScroll(velocity)`; **[CONTRACT+]** `ReaderNavigation` is an app-internal interface in reader_screen.dart, additive),
  `reader_screen.dart` (HUD, key handling, pause hooks next to `_recordInput`), `reader_sheet.dart` action list only (no new row layout), `pubspec.yaml` (wakelock).
- Tests: pure state-machine tests with a fake clock (start, pause on input, resume delay, sheet-open hold, end-of-book stop, 10-min idle stop, speed clamp);
  widget test with a fake ticker that offset advances proportionally and stops at maxScrollExtent; HUD golden (Ink, Paper); session-recorder test that the idle stop
  ends credit; profile-mode integration: 30 s scroll test with auto-scroll on (extend `scroll_perf_test.dart`; budget 32 ms worst frame, tile cache under cap);
  emulator check of keep-awake.

**A4. Keyboard and small things (P2, S each, pick the cheap ones).**
- Keys: Home/End (start/end of book), `+`/`-` (reader size steps via `ReaderSheet` constants), Ctrl+T (contents), Alt+Left (A2), Ctrl+Space (A3), `?` or F1 shortcut
  list in Settings > Reading. Files: `_onKey` in `reader_screen.dart` (+ a `shortcuts` const map for the help list). Tests: widget key tests.
- Empty/confusing states: Notes sheet empty text exists (`ann.empty`); add empty states for Sessions sheet (exists) and the Vault; none missing that justify a ticket.
- Android tap zones: keep thirds; add Settings > Reading toggle "Edge taps turn pages" (default on) and "Invert tap sides" (left-handed); **defer** unless the owner
  wants it. Volume-key page turning on Android: needs a platform channel; **defer** (P3).
- Discoverability: first-open reader hint ("Tap the middle for the menu. Right-click for the next page.") shown once (settings flag); **defer** to polish.
- Settings gets a **Reading** group (shortcuts list, tap behaviour, auto-scroll default speed) and later a **Data** group (below). `settings_screen.dart` currently has only Dictionary.

### Area 2: Delete / remove

Principles (proposed):
1. **Never delete a user's own file.** "Remove from library" tombstones the book and removes only things the app made (Android picker copies in `booksDir`,
   layout cache, chapter lengths). This matches library.md ("deletes no user file").
2. **Confirm only where loss is not trivially undoable** (books, bulk deletes, folders, clearing history). Single highlight/word/session = no dialog, **Undo snackbar**.
3. **Undo = deferred commit.** The item is hidden at once (an app-level `pendingDeletesProvider` set that list/paint providers filter on), a SnackBar "Deleted - Undo"
   shows for 5 s, and the repo tombstone is written only on timeout, on leaving the screen, or on `AppLifecycleState.paused`. Nothing is written to the
   op log during the undo window, so there is **no "resurrect after a tombstone" problem with the sessions "tombstone wins" rule**, and no repo `restore()`
   method (no contract change). Cost: a kill during the 5 s window loses the delete (harmless, the item is still there next start).
4. Sync (Phase 8): all of these are the existing tombstone writes (`deleted=true` op), so they replicate with the §9.3 rules; sessions use tombstone-wins; the
   op is appended on commit only.

**D0. Undo/confirm infrastructure (P1, M).**
- `app/lib/features/common/pending_deletes.dart` (Notifier of ids per kind + commit timer + `commitAll()` hooked to lifecycle/dispose), `undo_snackbar.dart`
  (SnackBar with tokens, `behavior: floating`, bottom margin above the tab bar/pill on phone using the 172/88 numbers from VISUAL_SPEC §5), and a styled
  **`ConfirmSheet`/dialog**: phone = `BottomSheetSurface` sheet, desktop = centred 420 dp card; **[CONTRACT+] design_system.md FINAL** (new component, precedent: HeatmapGrid/TimeBars
  were documented in stats.md instead), alternative: keep it app-level in `app/lib/features/common/confirm_sheet.dart` built from design_system tokens (default; no contract change).
- Tests: unit (timer commits once, undo cancels, commit on dispose/pause), widget (snackbar visible, Undo restores the row), golden of the confirm sheet (phone, desktop).

**D1. Highlights, notes, bookmarks (P1, M).** Delete from: selection toolbar (exists; add undo), Notes sheet in the reader and the book-detail lists (swipe-left on
phone, trash button on row hover/desktop), Vault Notes view (`vault/notes_section.dart`), "Delete all highlights of this book" (confirm) in the Notes sheet footer. Files:
`annotations/annotations_sheet.dart`, `annotations/annotation_actions.dart`, `annotation_providers.dart` (filter pending ids in `chapterAnnotationsProvider` and
`bookAnnotationsProvider` so painting hides at once), `vault/notes_section.dart`. Auto-sync: deleting the last annotation of a book should delete (or empty) `Books/<title>.md`:
**verify in `exporter.dart`, add a test**, no new behaviour for the file when a whole book is removed (Q3). Tests: widget (swipe, undo), exporter test for the empty-book case, bookmark toggle undo.

**D2. Vocab words (P1, S).** Swipe already hides; add undo + deferred commit, confirm-free; detail sheet "Remove" gets undo; lookup popup saved-state "Remove from Vault" if present.
Auto-sync already deletes the word note when the last card goes (`vocab_exporter.dart:67`). Tests: extend `app/test/features/vault`.

**D3. Reading sessions (P1, S-M).** In `SessionsSheet` rows: swipe/trash to delete one (undo), header "Delete all sessions for this book" (confirm sheet with count and total time,
no undo after confirm because the confirm is the guard), and in Settings > Data "Clear all reading history…" (confirm, shows count). Repo: use `save(s.copyWith(deleted: true))`
through a convenience in app (`SessionActions`), plus **[CONTRACT+] optional** `SessionsRepo.deleteMany(Iterable<String>)` for one transaction (stats.md FINAL; default: loop `save`, 2-line addition not needed).
Rule: the open session of a book being read right now is not deletable (hide the row while the recorder owns it). Effect on stats: all numbers drop (streak, heatmap, speed/time-remaining recompute); this is expected.
Tests: repo test that a tombstone survives a later smaller `save` (already guaranteed by `mergeSessions`, add the case), sheet widget tests, `stats_providers_test` for recomputation.

**D4. Books (P1, L = 3 tickets).**
- Behaviour: Library cover menu (long-press/right-click sheet `showOrganiseSheet`, `organise.dart`) and book-detail `…` get **Remove from library**. Confirm sheet:
  "Remove 'Title' from your library? Your file stays where it is. Your highlights, notes, vocabulary and reading history are kept." with an unchecked
  option **"Also delete its highlights, notes and reading history"** (default off, Q2) and, for Android picker copies, "This also deletes the app's private copy of the file."
  Then an Undo snackbar (deferred commit). The book disappears from Library/Home/Continue pill at once.
- Data: `BooksRepo.remove(String bookId, {bool alsoNotes})` and `restore` is unnecessary thanks to deferred commit. **[CONTRACT+] data.md/library.md FINAL**: new method, plus
  **indexer rule**: `upsertIndexed`/`touchFile` must not clear `deleted` (skip a tombstoned partialHash during scans; `ensureOpened` from the "Open a book" picker or an explicit
  "Add again" is the only thing that un-tombstones). Then on commit, in one transaction: `books.deleted=1` (op appended), tombstone its collection/tag links, drop `book_files`
  row, delete `layout_cache` rows and `book_chapter_lengths` row (device-local, regenerable), keep the cover file until a later purge, keep progress (so "finished" history survives, see D6).
  Outside the DB, off the UI isolate: delete the Android `booksDir/<hash><ext>` copy only (never a mirror file: the mirror re-syncs from SAF and the tombstone rule keeps it hidden; never a Windows user file).
  If the same file reappears via a different path, hash equality still hits the tombstone, correct.
- With the checkbox: tombstone the book's annotations (through `AnnotationsRepo.delete` each), its sessions (`save(deleted)`), and vocab cards with `bookId == id` stay (vocab is the owner's
  word list; only their `bookId` link goes stale and Vault already shows an unknown book as plain text). Undo restores nothing in the DB because nothing was written yet.
- Tests: data (tombstoned book hidden from `watchEntries`/`watchShelves`, indexer rescan does not resurrect, `ensureOpened` does, derived rows removed, links tombstoned, annotations/sessions kept or tombstoned per flag),
  indexer test with the real fixtures, library widget test (menu, confirm, undo, section counts, empty library state when last book removed), detail screen test, Android copy deletion test with a temp dir, integration (Windows + emulator).
- Phase 8 effect: the op is a `books` tombstone, which the merge treats as "deleted everywhere"; the later **Remove from this device** (F-SYN-04: delete local file, keep metadata, cloud-only) is a different action and
  the later **Cloud delete** (Settings > Cloud storage, 30-day grace) is the purge. See Q1: this default makes "Remove from library" a synced delete; the alternative is a device-local hide (a new `removed_books` table, schema v5).

**D5. Folders, collections, tags (P2, S).** Confirm sheet for removing a watched folder (text: books remain in the library as "not on this device"; checkbox "Also remove its N books from the library", default off, reusing D4 for all its books);
confirm + undo for deleting a collection; add tag management (list + delete with undo) to the Collections sheet or the book `…` menu. Files: `library/library_screen.dart` (`_FoldersSheet`), `library/organise.dart`, `library/library_providers.dart`.

**D6. Stats consistency after removals (P2, S).** (i) Titles for removed books on Stats: resolve through a provider that includes tombstoned books (`BooksRepo.byId` already reads any row; add a titles map watcher) instead of "Unknown book";
(ii) "Books finished" should count removed finished books too, so feed `finishedPercents` from the `progress` table (all rows) not only live library entries (small repo stream `ProgressRepo.watchAllPercents`, **[CONTRACT+]** data.md FINAL, or compute in app from `watchEntries` + a tombstoned-books query). Default: do (i) and (ii) so removing a book never rewrites history.

**D7. Settings > Data group (P3, S-M, can defer).** "Clear reading history", "Clear caches" (layout cache + chapter lengths + tile cache with MB shown), "Delete all highlights/notes" (typed confirmation). Not needed for v1 of this pass; D3 gives the history clear.

Exported Markdown/Obsidian files: removing a book never touches the owner's vault files by default; an optional checkbox "Also delete its exported note file" is deferred (Q3).

### Area 3: More stats and visualisations

All of these derive from existing `sessions` (+ chapter lengths + progress + library entries): **no schema change, no new data**. New domain code goes in a new file
`packages/domain/lib/src/stats_detail.dart` (pure Dart, one pass over sessions, returns `StatsDetail`), **leaving `StatsSummary`/`computeStats` unchanged** so the FINAL stats.md contract
is only extended (**[CONTRACT+]**: add an "extra stats" addendum to stats.md; the owner said stats.md may be reopened at M7). New app providers: `statsDetailProvider(range)`.
Performance: one `aggregateSessions` pass (O(n)) builds day, week, month, hour-of-day, weekday, per-book and records at once; test with 20,000 sessions < 20 ms in the VM; if it ever exceeds 16 ms on the phone,
move it to `Isolate.run` (the rule is no heavy Dart work on the UI isolate). `sessionsProvider` re-emits the whole list on any write; the reader does not watch it, so checkpoint writes while reading do not recompute.

| # | Visualisation / stat | Data source (derivable now?) | design_system component | Tests |
|---|---|---|---|---|
| S1 | **Reading time bar chart with range toggle** (Week 7 days / Month 30 days / Year 12 months; tap/hover a bar shows "Tue 9 Dec · 42 min"; prev/next period arrows later) | per-day / per-month sums of `activeSeconds` by local day of `startedAt` (yes, same rule as heatmap) | **new `BarChart`** (vertical bars, gradient fill on `line` track, value labels, axis labels, tooltip, selected bar) + a generic **`SegmentedChips`** toggle (promote the private one from `reader_sheet.dart` or reuse `LibraryChip`, tokens only) | domain bucket tests incl. DST days and week start Monday; component tests + goldens (phone, desktop, empty, long labels, text scale 1.3); screen test toggles range |
| S2 | **Time-of-day distribution** (24 hourly bars, plus "You read most in the evening") and **weekday average** | `startedAt..endedAt` local hours; credit `activeSeconds` split proportionally across the hours the wall interval spans (a session is capped at 30 min of silence so spans are short); midnight-crossing sessions already belong to the start day, hours still split | reuse `BarChart` (24 bars, thinner) | bucket tests: session spanning hours, midnight, DST; golden |
| S3 | **Pace trend** (pages/hour per week for the last 12-26 weeks, gaps where no data) | `charsRead / 1500` over `activeSeconds / 3600` per week; only sessions with `charsRead > 0`; yes | **new `LineChart`/sparkline** (CustomPainter, brand gradient line, dots, gap handling) | domain tests; painter golden; empty/one-point cases |
| S4 | **Records / totals tiles**: total time read, words read (chars / 6, shown with "about"), pages read, sessions, average and longest session, best day, reading speed in words/min (`estimateSpeed` global x 60 / 6), longest streak (exists) | all derivable from sessions; word count uses the stats.md convention (1,500 chars = 250 words) | existing `StatTile` (grid already supports any number) | domain tests; screen test; goldens refreshed |
| S5 | **Daily goal and today ring** ("Today 12 / 20 min", days the goal was met in the heatmap area as a marker row) | goal minutes in a settings key `stats.dailyGoalMinutes` (default 20); today's active time from sessions; **not the streak**: streak stays 5 min (FINAL definition) | `GradientProgressBar` (exists); optional new `ProgressRing` later | domain (goal days), settings widget test, screen test |
| S6 | **Per-book stats page** (opened from book detail "Reading stats ›" and from a Time-per-book bar): total time, sessions, first/last read, average session, pace, finish estimate (existing `bookRemainingProvider`), per-day bars for that book (`BarChart`), progress | `bookSessionsProvider(bookId)` + chapter lengths + progress; yes | `BarChart`, `GradientProgressBar`, `StatTile` | provider/domain tests, widget test, golden |
| S7 | **Finished-books timeline** (books per month bars + a cover strip "Finished in 2026": N) | finished = `percent >= .98`; date approximated by `progress.updatedAt` (`LibraryEntry.lastReadAt`) or the last session end; approximate if the owner reads past 98 % later (document) | `BarChart` + `CoverCard` strip | domain test for the date rule, widget test |
| S8 | **Heatmap day drill-down** (tap/click a cell lists that day's sessions with books) | sessions of that local day; yes | existing `HeatmapGrid` gains `onCellTap(date)` (**API-compatible**, add optional callback; its tooltip stays) + reuse `SessionsSheet` rows | component test, sheet test |
| S9 | **Time per book: show all / range** (top 8 now, add "Show all" and This month / Year / All toggle) | per-book sums; yes | existing `TimeBars`, `SegmentedChips` | tests |
| S10 | **Time by tag/shelf** (donut or stacked bar) | sessions join `LibraryEntry.tagIds` / shelf; derivable | new `DonutChart` or `StackedBar` | **defer** (needs a second new component, low value) |
Needs new data (none are proposed): pages per session as the reader saw them (not stored by design), per-day reading-start streak across devices (needs Phase 8), highlights per day (annotations `createdAt` is available, an easy later add).
Layout: Stats screen becomes a vertical stack: tiles (4 + records), reading-time chart, heatmap, time-of-day, pace trend, time per book, finished timeline (phone: 1 column of panels; desktop: two columns of panels under the tile grid, max 1080). `_Panel` moves to a shared widget (`stats/stats_panel.dart`) so new panels reuse it.

---------------------------------------------------------------------------------------------------------------------
## (c) Ticket breakdown (numbering as requested; see Q0 for the clash with Phase 8)

Order: **A (reader nav) -> B (delete) -> C (auto-scroll) -> D (stats)**. Why: A is tiny, daily-use value, no data. B must land **before Phase 8**, because it fixes the tombstone and
indexer semantics the op log will carry, and D3/D6 change what stats mean; retrofitting after sync is harder. C is the riskiest UX item (dependency, session semantics, perf), so it comes
after the simple wins but before stats. D is the largest and most design-heavy (goldens need the owner's eye) and is the least coupled, so it goes last and can be cut into Phase 8's
slack. Each chunk ends with a green `verify.sh`, the owner trying it, and a milestone ticket. All tickets are test-first, one at a time, per the usual routine.

### Chunk A: Reader navigation (801-806)
- **801** Reader tap rules as a pure function. Goal: extract `readerTapAction(kind, buttons, x, width, state)`; behaviour unchanged for touch. Acceptance: table test of every case; existing reader widget tests pass untouched.
- **802** Mouse: right click next, Shift+right / Back button previous, left click toggles chrome. Goal: A1. Acceptance: widget tests with mouse pointers in scroll and paged modes; touch tests unchanged; manual check on Windows.
- **803** Jump trail in `ReaderController` + `goBack()`. Goal: A2 logic. Acceptance: unit tests (threshold, order, Vault/TOC/search jumps push, bookmark on same screen does not).
- **804** "Back to where you were" chip + Alt+Left + sheet entry + mouse Back (when a trail exists). Acceptance: widget test and goldens (Ink, Paper).
- **805** Header: hover-reveal on desktop, caption "34 % · 2 h 10 min left", optional back arrow per Q4. Acceptance: widget tests; reader chrome goldens updated and viewed.
- **806** Keyboard additions (Home/End, +/-, Ctrl+T) and a shortcuts list in Settings > Reading. Acceptance: key tests; list matches `_onKey`.

### Chunk B: Delete and undo (807-818)
- **807** `PendingDeletes` + undo snackbar + confirm sheet (app level). Acceptance: unit + widget + golden tests (phone/desktop).
- **808** Highlights/notes/bookmarks: undo on toolbar delete; delete in reader Notes sheet; pending filter in annotation providers. Acceptance: widget tests; painted highlight vanishes at once and returns on Undo.
- **809** Vault: Notes view delete; Vocab swipe/detail undo. Acceptance: vault widget tests; exporter deletes last-card note (existing) and the empty-book `.md` case verified.
- **810** Sessions: sheet row delete + "delete all for this book" with confirm; stats recompute. Acceptance: widget tests; stats numbers change; tombstone survives a later save (repo test).
- **811** Data+indexer: `BooksRepo.remove` (tombstone, link tombstones, derived-row cleanup), indexer skips tombstoned hashes, `ensureOpened` un-tombstones. **[CONTRACT+ data.md/library.md, needs owner OK]** Acceptance: repo + indexer tests with fixtures; rescan does not resurrect.
- **812** App: Remove from library (cover menu, detail `…`), confirm with the "also delete notes and history" option, Undo, Android copy cleanup in a background isolate. Acceptance: library/detail widget tests, empty-library state, temp-dir copy test.
- **813** Folders confirm + "also remove its books"; collection delete confirm/undo; tag management with delete. Acceptance: widget tests.
- **814** Stats consistency after removals (titles of removed books, finished count). Acceptance: provider tests.
- **815** Integration tests (Windows + emulator): remove a book and undo, remove and rescan, delete a highlight and a session. Acceptance: pass on both.
- **818** Milestone gate, owner check, features `passes`. (816-817 spare: D7 Settings > Data group, deferred.)

### Chunk C: Auto-scroll (819-825)
- **819** Pure `AutoScrollState` (fake clock): start, speed steps, pause on input, resume delay, hold while sheet/chrome open, end-of-book stop, 10-min idle stop. Acceptance: table tests.
- **820** `ScrollReaderView` ticker + `ReaderNavigation` hook; pause hooks from `ReaderBody` pointer/key/wheel/selection. Acceptance: widget test with `tester.pump(Duration)` advancing offset, stops at the end.
- **821** HUD + sheet action + Ctrl+Space + Up/Down speed + persistence (`reader.autoScroll`). Acceptance: widget tests, HUD goldens (Ink, Paper).
- **822** Keep screen awake (Q5). Acceptance: calls made on start/stop/dispose (fake), emulator manual check. Dependency vetting recorded.
- **823** Session interplay test + decision from Q6; 30 s profile scroll test with auto-scroll. Acceptance: frame budget met, tile cache under cap, recorder idle-stop test.
- **824** Paged mode auto-advance (optional, can defer). Acceptance: timer-based turns, same pause rules.
- **825** Integration test (Windows + emulator) and milestone checkpoint with the owner.

### Chunk D: Stats (826-842)
- **826** Domain `aggregateSessions` / `StatsDetail` (days, weeks, months, hours, weekdays, records, words, goal days) + 20k-session perf test. Acceptance: table tests incl. DST and midnight; < 20 ms.
- **827** design_system `BarChart` (+ `SegmentedChips`) with goldens; gallery entry. Acceptance: goldens viewed against VISUAL_SPEC 5.8 conventions; no raw colours.
- **828** Reading-time panel with Week/Month/Year toggle. Acceptance: screen test, goldens (phone, desktop, empty).
- **829** Records tiles (words read, sessions, average/longest session, best day, words/min). Acceptance: tests, goldens.
- **830** Time-of-day and weekday panel. Acceptance: tests, golden.
- **831** design_system `LineChart` + Pace trend panel. Acceptance: painter goldens, gaps/one-point tests.
- **832** Daily goal setting and today progress. Acceptance: settings test, screen test.
- **833** Per-book stats page + detail link row. Acceptance: provider and widget tests, golden.
- **834** Finished-books timeline. Acceptance: date rule test, widget test.
- **835** Heatmap tap -> day sessions; Time per book show-all and range. Acceptance: tests.
- **836** Stats layout pass (shared `_Panel`, two-column desktop), refreshed `stats_phone/desktop/empty` goldens. Acceptance: owner approves goldens.
- **837** Integration test of the new panels on Windows + emulator. Acceptance: pass.
- **842** Milestone gate. (838-841 spare.)

Defer (listed above): paged auto-advance (824) if time is short, tag donut (S10), Settings > Data group (D7), first-run hint, volume-key paging, tap-zone settings, exported-file deletion option.
Docs to touch with the tickets (non-FINAL): `docs/CONTEXT.md` (Auto-scroll, Jump trail, Remove from library, Undo window), module docs addenda once the owner OKs the **[CONTRACT+]** items.

---------------------------------------------------------------------------------------------------------------------
## (d) Open questions for the owner (default in brackets)

- **Q0. Numbering.** You asked for 801+, but Phase 8 (sync) tickets will want 801+ too and `CURRENT_PHASE` is 8. [Number this work 801-842 and ask the Phase 8 chat to start at 851; or number it 7xx (716-798 are free).]
- **Q1. What does "delete a book" mean before Phase 8?** DESIGN §4.2 says Remove = device only (file deleted, metadata kept, cloud-only) and cloud delete is Settings-only. Options: (A) **tombstone in the library, user file untouched, synced as a delete, indexer honours it** [default; fits §9.3/§9.4's tombstone-then-purge and needs no schema change]; (B) a device-local hide (new `removed_books` table, schema v5; stays on the phone when removed on the laptop). Phase 8 then adds "Remove from this device" and "Cloud delete" on top either way.
- **Q2. Remove a book and its notes/history?** [Keep highlights, notes, vocab, sessions by default; an unchecked "also delete" option in the confirm sheet.]
- **Q3. Exported Obsidian files on removal?** [Never touched; deferred optional checkbox.]
- **Q4. Back affordance in the reader.** DESIGN §6.5 limits the header to `A` and `×`. [Keep `×` (it is "close/back"), add hover-reveal on desktop, the progress caption, and the jump-back chip; no back arrow.] Also: mouse Back button = previous page, or "jump back" when a trail exists? [Jump back when a trail exists, else previous page.]
- **Q5. Dependency for keep-awake.** [`wakelock_plus` after dependency-vetting; fallback is an Android-only MainActivity channel.] Also OK to add `Ctrl+Space`?
- **Q6. Does auto-scroll count as reading time?** [Yes, bounded by the 10-min no-input stop; no tracker change.]
- **Q7. Left click on desktop.** [Toggles chrome anywhere; right click next, Shift+right click previous.] Alternative: left click does nothing except selection/annotations and chrome is toggled by hover/keys.
- **Q8. New feature ids.** features.json can't be extended by agents. Suggested: F-RDR-07 mouse navigation, F-RDR-08 jump back, F-RDR-09 auto-scroll, F-LIB-07 remove from library, F-ANN-05 delete with undo (annotations/vocab/sessions), F-STA-04 extended stats, F-STA-05 per-book stats. [Add them as `passes:false` before ticket 801.]
- **Q9. Contract additions.** Approve the **[CONTRACT+]** list in one go: ReaderController/ReaderNavigation additions (A2, A3), BooksRepo.remove + indexer tombstone rule (D4), `ProgressRepo` percents stream (D6), optional `SessionsRepo.deleteMany`, stats.md addendum (`StatsDetail`, new components documented there as done for HeatmapGrid). [Yes.]

---------------------------------------------------------------------------------------------------------------------
## (e) Risks

1. **Indexer resurrection (high):** `upsertIndexed` and `touchFile` set `deleted=false` today (`library_impl.dart:163,229`). Without the D4 rule, removing a book is undone by the next rescan or file-watcher event, and an Android SAF mirror re-sync. First test to write in 811.
2. **Phase 8 semantics (high):** a book tombstone becomes a synced "deleted" op; it must not be confused with F-SYN-04 "Remove from device". Ops are appended only on commit (deferred), and sessions' "tombstone wins" means a session delete cannot be undone after commit: the undo window is the only undo. Q1 decides this before sync design hardens.
3. **FINAL contracts:** reader.md (controller, `ReaderNavigation`), data.md/library.md (books remove, indexer), stats.md (new derived types, no UI edits to sessions in Phase 7 note), design_system.md (new components), DESIGN §6.5 (header icons). Nothing here edits them without a ticket-level OK; all additions are additive and listed in Q9.
4. **Auto-scroll vs session accounting:** anchor changes count as input (`SessionTracker.position`), so without the 10-min idle stop it can inflate time, streaks and pace. Test with a fake clock.
5. **Auto-scroll performance and keep-awake:** continuous `jumpTo` stresses the tile pipeline longer than normal scrolling; re-run the T715-style profile test (budget worst frame 32 ms, cache under 150 MB). Android battery with the screen forced on; wake lock must release on stop, pause, route pop and `AppLifecycleState.paused`. New plugin adds a Windows/Android build surface.
6. **Mouse right click on Windows/trackpads:** the OS may show a context menu or treat two-finger tap as secondary; verify on the owner's laptop (touchpad). Right click must not conflict with the library cover menu (different screen) or text-selection toolbar (the toolbar opens on tapped highlights with the primary button).
7. **Stats cost over many sessions:** one session per reading burst, more with 30-min breaks; five years is on the order of 10k rows. All stats must come from one pass (`aggregateSessions`), tested at 20k rows, no per-panel re-scans; `statsSummaryProvider` already recomputes on every session write when the page is open, which is fine because the reader (the writer) is not under it.
8. **Deferred-commit edge cases:** app kill in the 5 s window (delete lost, harmless), two quick deletes (independent timers keyed by id), navigating away (commit on dispose), pending ids must be filtered in every consumer (painting, lists, exporter input) or a "deleted" item can still be exported during the window; exporters read the repo, so they see it undeleted until commit: acceptable and documented.
9. **Stats semantics change on deletion:** deleting sessions lowers streak/heatmap/speed estimates (time remaining recomputes); removed finished books must not lower "Books finished" (D6).
10. **Golden approval load:** chunk D adds about six new golden surfaces; the repo rule says the owner approves goldens, so plan one review pass at 836 and batch screenshots.
