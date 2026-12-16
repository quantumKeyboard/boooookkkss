# Owner TODO

Items only the owner can do. Each phase chat adds to this list when it closes; tick items off when done.

## From M0
- [x] (2026-12-14: pushed) Push `main` to GitHub when you want (agents never push).
- [x] Put the logo PNG (1024², SVG too if you have one) in `app/assets/brand/` before Phase 2 (tickets 201, 207).
- [x] Send the design inspirations from the claude.ai chat "rust book reader" over Remote Control; they go into `docs/design/INSPIRATIONS.md`. (done 2026-12-13; no mockups will come)
- [x] (2026-12-14: owner took the defaults) superseded by the M3 read. Optional: in a fresh Git Bash, run `cd app && flutter run -d windows` and look at the placeholder window.

## Decided by the supervisor on your behalf (M0 checklist), reopen any you disagree with
- ADR 0002 pin accepted: MuPDF 1.28.7, NDK 28.2, API 26, TOFU_CJK_EXT/EMOJI/HISTORIC font cut.
- tesseract/zxing/barcode libs stay for now; T102 measures binary size and may drop them.
- `Bash(bash tool/*)` and `Bash(python tool/*)` allow rules kept: agents run their own repo scripts.
- Git-guard gaps (D3) fixed in Phase 1 (ticket 112), not accepted as-is.
- minSdk 26 lands with ticket 107.
- `fixtures/SOURCES.md` accepted: Project Gutenberg public domain + CC0 generated files.
- Android device checks before Phase 9 run on the emulator; the S25+ is needed only for the local-LLM recap tests (Phase 9).

## From M1 (2026-12-14, phase 1 closed in an interactive session; the loop is retired, see `prompts.md`)
- [x] (2026-12-14: owner took the defaults) superseded by the M3 read. Look at a book on the laptop: `cd app && flutter run -d windows`, tap **Engine probe (dev)**, tap each fixture.
      (The probe was deleted in T318: use **Open a book…** in the reader instead; the M3 items below cover it.)
- [ ] Same on the S25+ (USB debugging): `cd app && flutter run -d <device-id>`. When it shows page 1 of the EPUB and
      the PDF, flip `F-ENG-05` `passes` to true (its only unverified step) and commit.
- [x] Proposals 108 and 110 approved and applied (2026-12-14).
- [x] (2026-12-14: TXT dropped, ADR 0011) Decide TXT support before Phase 3 persists anchors (the Phase 3 prompt asks you): the chapter-text reference layout costs 8.6–12.7 s per
      `.txt` chapter (ADR 0009). Either change the reference layout or drop TXT (DESIGN §3 says "to verify").
- [x] (2026-12-14: owner took the defaults) kept as applied. Reopen if you disagree: proposal 109 was applied by the session (`BookDocument.outline({required String bookId})`
      in the FINAL `docs/modules/reader_ffi.md`), as its recommended option.
- [x] (2026-12-14: pushed) Push `main` when you're happy with it.

## From M2 (2026-12-14, waiting for acceptance)
- [x] Look at the component gallery: `cd packages/design_system/example && flutter run -d windows`; compare with `docs/design/VISUAL_SPEC.md` §3.
- [x] Look at the shell on Windows (`cd app && flutter run -d windows`) and on Android (emulator or S25+); compare with §3.11, §3.12, §5.11.
- [x] When accepted, flip `F-DS-04` `passes` to true (the session does it when you accept in the chat).
- [x] (2026-12-14: owner took the defaults) no Windows splash. Windows has no splash beyond the native window (decision in T207). Say if you want one.
- [x] (2026-12-14: pushed) Push `main` when you want (agents never push).

## From M3 (2026-12-14, waiting for acceptance)
- [x] (2026-12-14: accepted) Read a real book for 30 minutes on the laptop (`cd app && flutter run -d windows --release`) and on the S25+ or
      emulator. This is M3's acceptance.
- [x] (2026-12-15: owner confirmed EPUB and PDF page 1 on the S25+; flipped) On the S25+: open a book. When page 1 of an EPUB and a PDF shows, F-ENG-05's last step is done: say so and the
      session flips it. Also watch scroll smoothness and open speed there. The emulator's GPU translation is no
      stand-in for a phone (it fails the 32 ms frame bound on P&P; the desktop passes with a 3–22 ms worst frame).
- [x] (2026-12-14: owner took the defaults) approved; implemented by a Phase 4 ticket. Decide `harness/proposals/317-open-without-default-layout.md`: it saves ~150 ms per open and would bring P&P's
      cached open (398–455 ms Windows, ~500 ms emulator) under the 400 ms budget. It needs a FINAL `libreader.h`
      comment change.
- [x] (2026-12-14: owner took the defaults) the rows stay. Say whether the reader sheet's extra rows stay: theme swatches, Scroll/Pages, and Contents · Search · Go to.
      DESIGN §6.4 lists only typography.
- [x] (2026-12-14: owner took the defaults) left as the font designs it. OpenDyslexic shows wide letter spacing. It looks like the font's own design; say if it should be tightened.
- [x] (2026-12-14: pushed) Push `main` when you want (agents never push).


## From M4 (, accepted 2026-12-14)
- [x] (2026-12-14: tested, good) On Windows (`cd app && flutter run -d windows`): add a real folder of books with **+ → Add folder**; see the shelves in the sidebar
      and the covers; hover a cover for 1.3 s (it should rise with a soft shadow) and click it for the detail screen; Continue opens
      the reader. Compare with VISUAL_SPEC §5.2 and §5.3.
- [x] (2026-12-14: tested, good) On the S25+ (a debug build over USB, or an APK): **+ → Add folder**, pick a folder on the phone with the system picker, wait for the
      mirror (a big folder takes a while the first time); check covers, shelves, press and hold a cover for 1.3 s (haptic, lift), drag
      to open it, and that the reader opens from the Library. Relaunch and check no new grant is asked.
- [x] (2026-12-14: keep as is, no title) Decide: the Library's top bar on phones shows the logo tile and the `…` / `+` pill, no title (VISUAL_SPEC §5.2 says so); say if it should say "LIBRARY".
- [x] (2026-12-14: keep as is) Decide: the grid shows no title text on a cover that has a picture (only the fallback tile has one). OK?
- [x] (2026-12-15: confirmed, flipped) F-ENG-05 (from M3) was waiting for page 1 of an EPUB and a PDF on the S25+; the M4 check above covers it too.
- [ ] Push `main` when you want (agents never push).

## From M5 (Phase 5, overnight session 2026-12-15: decisions set aside for you)
- [ ] **Annotations spec frozen without you** (kickoff): `docs/modules/annotations.md` (+ the Phase 5 sections of `domain.md`
      and `data.md`) were marked FINAL during the overnight session so tickets could proceed. Skim the interfaces; any of
      them can be reopened at M5. Notable choices: anchors = (bookId, chapter, UTF-16 offset in chapter text) + 32-unit
      prefix/suffix + quote capped at 1,000 units; a lost highlight is kept and listed as "text not found", never deleted;
      `AnnotationsRepo` has no "books with annotations" query (export-all walks the library instead).
- [ ] **Chapter-text cache cap** (Phase 5 note 2, T503 → T516). Measured on `fixtures/one-chapter.epub` (P&P as ONE chapter,
      733k UTF-16 units), Windows Release: building its chapter text takes **312 ms** and keeps **≤ 4.4 MB** in the cache
      (2 B per unit + 4 B per content unit); the transient peak while building is ~50 MB working set (the reference layout).
      After every relayout the first `pageText` of the chapter re-counts the whole chapter under the doc mutex:
      **194–263 ms** (fonts 12–28 pt; the next page then takes 0.3–0.7 ms). Today's cap is 4 chapters, so the worst case
      is 4 × (giant chapter). **Recommendation:** keep the 4-chapter count cap AND add a **24 MB** cap (evict least recently
      used until under it, but always keep the chapter just built). P&P-sized books never hit it; a 4-million-character
      one-chapter book (~24 MB) would keep only itself. Say "24 MB" (or another number) and T516 applies it.
- [ ] **Highlight colours** (T504): five muted marker hues in `packages/design_system/lib/src/reader_highlights.dart`
      (yellow, green, blue, pink, purple; none teal), multiplied on light reader themes and a 30 % tint on dark ones.
      They are an addition to design_system (FINAL spec lists tokens, not this palette). Say if you want other hues or count.
- [ ] Housekeeping (not done, your call): `app/test/features/detail/failures/` (golden failure images from T413) is
      committed; it is test output and could be deleted and git-ignored.
- [ ] **Detail goldens updated** (T510): "Notes" and "Highlights" on the book detail screen are now active rows (`textHi`,
      VISUAL_SPEC §5.3) that open the book's list; "Vocab from this book" stays dim until Phase 6. Only those two labels
      changed in `app/test/features/detail/goldens/*.png`.
- [ ] **Proposal 511 (ZWSP)**: `harness/proposals/511-zwsp-separator.md`. CJK exports are already clean; Thai shows a
      space wherever the book had a zero-width space until this lands. Recommend: apply with a Thai fixture in Phase 6/8.
- [ ] **T525: one-chapter books reopen in ~940 ms** (budget 400 ms; P&P: ~310 ms). This is not caused by annotations:
      without them it is 939 ms. It is the giant-chapter cost (the chapter text is rebuilt on open), the same family
      as T516. Options are in the ticket: persist chapter text per layout; show tiles before the exact locate; or
      accept a longer budget for such books. Your call; it doesn't block M5.

## From M6 (Phase 6 kickoff, 2026-12-15)
- [ ] **Add the feature entry to `harness/features.json`** (only you may): `F-VOC-05`, phase 6, "Notes view across books",
      acceptance: "the Vault's Notes section lists every highlight, note and bookmark of every book and opens the reader at
      it", "annotation exports go to `Books/` and word notes to `Vocabulary/` of the one notes folder", "flat exports from
      Phase 5 move into `Books/` without touching other files". Tickets 612-614 and 617 already name it. Commit it before
      the first ticket that flips it (the check `tool/check_features.sh` compares with HEAD).
- [ ] **Re-upload the WordNet database and make the download reachable** (ticket 603). You uploaded the first build; the
      app now expects the final one. `build/wordnet/wordnet-3.0.db.gz` (rebuilt, reproducible) has sha256
      `7905a1ce0e8b5ed28cf5e4e037cadaa9372b396d979e6be375dd5f9b9875c177`, 9,981,287 bytes. Replace the asset of the release
      `data-wordnet-3.0` with it (or tell me and I run `gh release upload --clobber`). The URL in `WordNetManifest.current`
      is `.../releases/download/data-wordnet-3.0/wordnet-3.0.db.gz`. **The repo is still private**, so a phone gets a 404:
      make the repo public (AGPL asks for open source anyway), or tell me to host the file elsewhere. Until then Android
      tests use a local server. If a later ticket changes the database, I will say so and the file must be uploaded again.
- [ ] Phase 5 leftovers still open (see "From M5"): T516 MB cap, T525 one-chapter open time, proposal 511 (ZWSP; Thai shows
      a space; vocabulary sentences inherit it), highlight palette, annotations spec review.

## M6 close (2026-12-15): what I need from you
- [x] **Make the repository public, or tell me where to host the database.** A phone downloads the WordNet file from the
      GitHub release; while the repo is private that is a 404, so on Android the dictionary cannot be fetched (the Windows
      build ships it inside the app). Everything else was tested against a local server.
- [x] **Re-upload the database asset** (replaces the stale first upload): `build/wordnet/wordnet-3.0.db.gz`, sha256
      `7905a1ce0e8b5ed28cf5e4e037cadaa9372b396d979e6be375dd5f9b9875c177`, 9,981,287 bytes, to the release `data-wordnet-3.0`.
      Say "upload it" and I run `gh release upload data-wordnet-3.0 build/wordnet/wordnet-3.0.db.gz --clobber`.
- [x] After both: on the phone, open a book, long-press a word, **Look up**, tap **Download**; this is the one step that
      keeps **F-VOC-01** from being marked passing.
- [ ] Vocabulary test dependency: `crypto` was added to `app/` dev_dependencies (tests only).

## From M7 (2026-12-15, waiting for acceptance)
- [x] (2026-12-15: accepted) Read for a few minutes on the laptop (`cd app && flutter run -d windows --release`) and on the phone (release APK: `app/build/app/outputs/flutter-apk/app-release.apk`), then follow the M7 checklist in the chat; say **accepted** (or what is wrong).
- [x] After acceptance the session flips F-STA-01..03 and writes `CURRENT_PHASE` 8.
- Decided on your behalf at kickoff (you said to run the phase through): the numbers in `docs/modules/stats.md` "Definitions" (idle 120 s, a 30 min silence ends a session, sessions under 5 s dropped, a standard page is 1,500 chars, streak day = 5 min, finished = 98 %, heatmap levels 15/30/60 min, speed from the last 10 qualifying sessions with a global fallback). Reopen any you disagree with; each is one constant.
- Not in Phase 7 (no feature asks for it): Home's streak and "time left" (VISUAL_SPEC 5.4); the providers are ready for it.

## From the polish pass (716-752), checks batched at the end (M7d)
- [ ] **A. Reader navigation** (laptop with mouse AND touchpad, then phone): right click = next page, Shift+right click or mouse Back = previous page, left click in the middle shows the menu; after a contents/search jump the *Back to where you were* chip, Alt+Left and the mouse Back button return; hovering the top edge shows the header with `34 % · 2 h 10 min left`; Home/End/+/-/Ctrl+T; Settings > Reading lists the shortcuts. Does a touchpad two-finger tap act as right click?
- [ ] **B. Delete and undo** (both devices): delete a highlight, a note and a bookmark (reader toolbar, Notes sheet, Vault) and tap Undo inside 5 s; swipe a Vault word away and Undo; delete one reading session and "Delete all sessions of this book" in the book's sessions sheet; Remove from library from a cover's menu and from the detail `…` (file stays in Files / on disk, Continue pill and Home update, Undo brings it back, a rescan does not); on the phone a book opened with the picker loses the app's private copy only; remove a folder with and without "Also remove its N books"; delete a collection and a tag with Undo. Note: books removed with their folder stay removed until you open the file again (T727 rule), so re-adding the folder does not revive them: tell me if you want an "Add again".
- [ ] **C. Auto-scroll** (laptop, then phone): in a book (scroll mode) open the menu and choose Auto-scroll, or press Ctrl+Space; it should glide down by itself; Up/Down (or the + and - on the pill) change the speed (Very slow to Very fast), Esc or the stop button ends it; touching or scrolling pauses it and it resumes about 1.5 s after you let go; opening the menu holds it; it stops at the end of the book and after 10 minutes with no input; the pill fades after 3 s and comes back when you move the mouse or tap; the screen does not dim or lock while it runs (phone: leave it a minute past your normal screen timeout) and does again after it stops. Paged mode does not auto-scroll (deferred, T738): tell me if you want it. Is 1x about the speed you read at?
- [ ] **D. More stats** (Stats tab, laptop and phone): after reading a while, check the panels top to bottom: **Today** (time against the goal; change the goal in Settings > Stats, 5 minute steps), **Reading time** (Week, Month, Year; hover or tap a bar for its day), **Records** (total, words, pages, sessions, average and longest session, best day, words per minute), the heatmap (tap a day to see that day's sessions with their books; delete one with Undo), **When you read** (Hour of day and Weekday), **Reading speed** (pages per hour, last 12 weeks), **Time per book** (Month, Year, All time, Show all; tap a book), **Finished** (books per month and this year's covers). Tap a book in Time per book, or open a book's detail > Reading stats: its own page with progress, time, sessions, pace, first and last read and a chart. Decide: are the numbers believable (words per minute, pages per hour), is anything missing or noisy, and does the desktop two-column layout read well? Reference screenshots are the goldens `app/test/features/stats/goldens/stats_phone.png`, `stats_desktop.png`, `stats_empty.png` and `book_stats_phone.png`.
- [x] (2026-12-16) Decided: a removed book disappears completely and stays removed; no "match my pace" auto-scroll.

## Before Phase 8 (Sync through Drive, ADR 0013)
- [ ] Create the Drive folder layout you described: `books/library`, `books/poetry` (the shared books), `laptop/` and `phone/` (one per device). Tell me the exact folder names at Phase 8 kickoff.
- [ ] Decide whether the Windows app should watch `D:\Books` or the Drive copy of `books/` (a book found in both counts once, by its content hash).
- [ ] Phase 8 starts with a spike on your S25+ (USB debugging): can the app read and write the Drive folder through the Drive document provider fast enough and offline? If not, the fallback is a folder-sync app that mirrors Drive to a local folder on the phone.
- [ ] Your agent in `D:\Books` may reorganise `books/` and read the device folders; it must never edit `ops/` or write into another device's folder (DESIGN §9.6).
