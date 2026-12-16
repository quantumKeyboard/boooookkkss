# boooookkkss — Design

> The single source of truth for what we are building and why.
> Decisions here are settled. To change one, write an ADR in `docs/adr/` first, then update this file.

---

## 1. Product

**boooookkkss** is a personal book reader for **Windows (desktop)** and **Android (mobile)**.
It opens most digital book formats, organises them into shelves from the folders on disk,
and keeps highlights, notes, vocabulary and reading stats in sync between devices through a drive-synced folder.

**North star:** a reader the owner uses *every day*. Reading must be calm and fast;
everything around reading may be creative and artistic.

**Single user.** No accounts, no multi-tenant concerns. Sync is a plain folder that the owner's drive client (Google Drive) keeps identical on every device; the app has no account, credentials or network code for it (ADR 0013).

### Non-goals (V1)
- iOS / macOS / Linux (AGPL + App Store conflict; not needed).
- DRM-protected books (Kindle, Adobe DRM).
- Library-wide full-text search (tantivy-style index) — V2.
- Dictionary languages other than English.
- DjVu and CBR (not supported by MuPDF) — V2 if ever.
- Realistic 3D page curl (possible later with shaders; not V1).
- Pretext-style custom text layout (parked idea).

---

## 2. Platforms & licensing

| Item | Decision |
|---|---|
| Desktop | Windows 10/11 x64 |
| Mobile | Android (min SDK 26), arm64-v8a devices; x86_64 for the emulator |
| Owner's devices | Windows laptop; Samsung Galaxy S25+ (12 GB RAM) |
| Rendering engine | **MuPDF** (C), via a thin C shim `libreader` |
| License | **AGPL-3.0** (required by MuPDF). The repo is open source. |
| UI | **Flutter** (Dart). Impeller renderer. |

---

## 3. Formats

Handled by MuPDF. Confirm each against the pinned MuPDF version in Phase 1 and record results in `docs/adr/0002-mupdf-agpl.md`.

| Kind | Formats | Layout |
|---|---|---|
| Fixed | PDF, XPS, CBZ, images | pages as authored |
| Reflowable | EPUB, MOBI (DRM-free), FB2 | MuPDF lays out with our size/font/CSS |
| To verify | Markdown, Office docs | depends on MuPDF version; not promised |
| Not supported | TXT | dropped (ADR 0011): its chapter text costs seconds per chapter |

---

## 4. Features (V1)

### 4.1 Reader
- **Continuous scroll (default)** and paged mode, switchable per book; default from settings.
- Reflowable: font family, font size, line spacing, margins. Fixed: zoom, fit-width, fit-page.
- Table of contents, in-book search, go-to position, saved position per book.
- Reader themes (see §6.4). Brightness is **left to the system** — no in-app brightness control.
- Tap centre → reveal header + reader sheet. Header hides on scroll.
- Selection → highlight / note / dictionary / copy.
- Saved vocab words show a **soft dotted teal underline** in every book; tap → saved definition.
- PDFs in dark themes: text inverted, **images not inverted** (use MuPDF image-block info).

### 4.2 Library
- **Every folder (at any depth) under a watched root is a shelf.** Shelves are shown **flat**;
  name collisions show the parent path ("Fiction / Classics").
- Mobile: 2-column cover grid (PocketShelf style). Desktop: wider grid; same visual language.
- "Currently Reading" section first, then one section per shelf.
- Bookmark **ribbon** (teal gradient) on in-progress books; progress % under the cover.
- **Pull-out interaction:** after **1.3 s** of hover (desktop) or press-and-hold (mobile),
  the book eases out 8–12 px with a soft shadow + light haptic (mobile). Leave/release = cancel.
  On mobile, dragging after the pull opens the book.
- Collections (curated, cross-shelf) and Tags (free labels).
- Remove a book = **remove from the library** (a synced tombstone: the book disappears on every device). The app never
  deletes the book file; opening the file again brings the book back. There is no cloud storage to delete from.

### 4.3 Book detail (PocketShelf style)
- Hero tinted with the book's **dominant cover colour**, fading to Ink (`#0A0B0B`). Cover peeks from the top.
- Condensed uppercase title + author. Round translucent back / settings buttons. One big round **Continue** button.
- Rounded sheet with: **PROGRESS** + %, gradient bar, "X hours Y minutes remaining · based on N reading sessions",
  All reading sessions ›, ornamental divider, **WHERE YOU LEFT OFF** (recap), All notes ›, All highlights ›,
  Vocab from this book ›.

### 4.4 Annotations
- Highlights (colours), notes, bookmarks. Stored by **text anchors**, never page numbers (§8).
- Markdown export per book (frontmatter + quotes + notes + location). **Manual export and auto-sync to a folder** (e.g. an Obsidian vault).

### 4.5 Dictionary, thesaurus, Vocabulary Vault
- Offline **WordNet** (definitions + synonyms/antonyms) as SQLite.
  Desktop: bundled. Android: downloaded on first use (~30–40 MB).
- Lookup: double-click (desktop) / long-press (mobile) → popup with definition + synonyms + **Save to Vault**.
- **Vocabulary Vault:** each saved word is a minimal card (word, definition, synonyms, the sentence it came from, book).
- Obsidian export: one note per word, linking `[[Book Title]]`. Manual + auto-sync.

### 4.6 Reading stats (soft neubrutalism, dark)
- Sessions recorded automatically; idle > 2 min pauses the timer.
- Daily streak, time per book, yearly heatmap (GitHub-style), pages/hour, time remaining per book.

### 4.7 Recap — "Where you left off" (Android only, manual trigger)
- See §10. Generated on the phone with a local LLM; synced as text so Windows **displays** it read-only.

### 4.8 Sync (drive-synced folder)
- See §9. Metadata travels as per-device op logs inside the synced folder; book files are plain files in its `books/` folder. Android copies a book when it is opened; pin shelves offline.

---

## 5. Navigation (Apple Books style)

**Android:** floating bottom tab bar — **Home · Library · Vault · Stats** — with **Search** as a separate circular button on the right.
Settings behind an avatar/gear at top-right. A floating **continue-reading pill** (cover, title in condensed caps,
"CONTINUE READING FROM PAGE 22", play button) sits above the tab bar on every top-level screen.

**Windows:** the same destinations become a **left sidebar**; shelves are listed under Library in the sidebar.
The continue-reading pill sits at the bottom of the content area.

| Destination | Contents |
|---|---|
| Home | Large continue card, recent books, streak, recent highlights |
| Library | Shelves grid, collections, tags |
| Vault | Vocab cards + highlights & notes, with export actions |
| Stats | Soft-neubrutalist dashboard |
| Search | Library, highlights, vocab |

---

## 6. Visual identity

### 6.1 Brand
- Name: **boooookkkss** (always lowercase). Logo assets supplied by the owner (PNG + others) — placed in `app/assets/brand/`.
- Palette: **teal + black, with gradients.** App chrome is dark by default; a light chrome variant is optional (later).

| Token | Value | Use |
|---|---|---|
| `ink` | `#0A0B0B` | App background |
| `surface` | `#141716` | Sheets, cards |
| `surface2` | `#1D2120` | Raised elements, pill, tab bar |
| `line` | `#2A2F2E` | Borders, dividers, neubrutalist outlines |
| `teal` | `#14B8A6` | Primary accent |
| `tealLight` | `#5EEAD4` | Highlights, active states |
| `tealDeep` | `#0B3B38` | Gradient ends, neubrutalist shadows |
| `textHi` | `#EDEBE6` | Primary text on dark |
| `textLo` | `#9AA3A1` | Secondary text |

- **Brand gradient:** `#5EEAD4 → #14B8A6 → #0B3B38` — progress bars, ribbons, streak, heatmap, pill glow.
- **Hero gradient:** dominant cover colour → `ink`.

### 6.2 Typography (all OFL, bundled)
| Role | Font |
|---|---|
| Display: titles, pill, big numbers | **Oswald** (fallback: Barlow Condensed) |
| Section headings (elegant serif caps) | **Cormorant Garamond** |
| UI body | **Manrope** |
| Reader fonts | **Andada Pro, Lora, Literata, Manrope, Raleway, OpenDyslexic** |

### 6.3 Components
Round translucent icon buttons · floating pill · rounded sheet (28 px top radius) · serif-caps section header ·
ornamental divider (line — tiny line icon — line; icons: spectacles, open book, quill, bookmark) ·
gradient progress bar · ribbon · cover card with soft shadow · stat tile (neubrutalist).

### 6.4 Reader themes (independent of app chrome)
| Theme | Background | Text |
|---|---|---|
| **Ink** (default) | `#141312` | `#E6DFD3` |
| OLED | `#000000` | `#CFC8BC` |
| Paper | `#FAF0E4` | `#1C1A17` |
| Sepia | `#F1E3C8` | `#3B2F22` |
| Dusk | `#1E2228` | `#D5D9DF` |
| Moss | `#18201B` | `#D9E2D6` |

Each theme defines: background, text, header band, accent, surface (sheet). The sun/moon toggle in the reader
sheet switches between the user's chosen light and dark reader themes.
Inside the reader, teal appears only in vocab underlines and the size slider. **No gradients in the reader.**

### 6.5 Reader view (from the owner's reference)
Slightly darker header band; bold geometric-sans title; only two icons (`A`, `×`). Large serif body, generous
line height, first-line indent, wide margins. Reader sheet: rounded top; sun/moon toggle; horizontal font row
(selected = full contrast, others dimmed); size slider (small T → large T, ticks); second row: line spacing + margins. Nothing else.

### 6.6 Stats page
Soft neubrutalism on dark: `surface` tiles, 2 px `line` borders, chunky offset shadows in `tealDeep`, teal heatmap, Oswald numbers.

### 6.7 Motion
Library/detail may be expressive (hero transitions, cover lift, pill glow). Reader motion is minimal (fades only).
Respect the OS "reduce motion" setting.

---

## 7. Architecture

```
┌──────────────────── Flutter UI (app/) ──────────────────────────────────┐
│ Home · Library · Book detail · Reader · Vault · Stats · Search · Settings│
│ Adaptive: Android (tab bar, sheets) / Windows (sidebar, panels)          │
└───────────────▲───────────────────────────────┬─────────────────────────┘
                │ Riverpod                       │ commands
┌───────────────┴───────────────────────────────▼─────────────────────────┐
│ packages/domain  (pure Dart: entities, anchors, HLC, merge rules, stats)  │
├──────────────┬──────────────┬──────────────┬──────────────┬────────────┤
│ reader_ffi   │ data (drift) │ indexer      │ dictionary   │ sync (dir) │
│ (FFI → C)    │              │ (isolate)    │ (WordNet)    │ recap (LLM)│
└──────┬───────┴──────────────┴──────────────┴──────────────┴────────────┘
┌──────▼──────────────────────────┐
│ native/libreader: C shim + MuPDF │  worker threads, cloned fz_context per thread
└─────────────────────────────────┘
```

### 7.1 Repo layout
```
app/                     Flutter app (features/: home, library, detail, reader, vault, stats, search, settings)
packages/design_system/  tokens, typography, themes, components, golden tests
packages/domain/         pure Dart model + logic (no Flutter, no IO)
packages/data/           drift database, repositories
packages/reader_ffi/     Flutter FFI plugin: bindings + async render service (builds native/libreader)
packages/indexer/        folder scan, hashing, metadata, covers, dominant colour
packages/dictionary/     WordNet access + vocab
packages/sync/           synced-folder engine (op logs, merge)
packages/recap/          on-device LLM recap (Android)
native/libreader/        C shim source, include/libreader.h, tests, MuPDF build scripts
third_party/mupdf/       git submodule pinned to a release tag
fixtures/                public-domain test books
```
Dart **pub workspace** at the root (`pubspec.yaml` with `workspace:`).

### 7.2 Key technical rules
- **Never block the UI isolate.** MuPDF work runs on native worker threads; results return via `Dart_PostCObject` to a `ReceivePort`.
- Pixels → `ui.ImageDescriptor.raw` (no second copy into Dart heap).
- **Tile-based rendering** (≈512 px tall tiles) inside a virtualised scroll view.
- Caches are LRU **capped in MB**: desktop 150 MB, Android 100 MB; on Android flushed on `AppLifecycleState.paused`.
- Covers stored as small WebP files on disk, never full-size in memory.
- Heavy Dart work (scan, export, sync merge) runs in background isolates.
- State: **Riverpod**. DB: **drift** (SQLite). Folder watch: `watcher` (desktop); Android uses SAF tree URI + rescan on resume.

### 7.3 Continuous scroll for reflowable books (decided: ADR 0009)
Decided in ADR 0009 (T110 spike): normal pagination at the viewport size plus a cached per-chapter
page-offset table (first offset, content top, content bottom per page). Continuous scroll stacks pages
cropped to their content. The "one tall page per chapter" layout was measured and rejected.

---

## 8. Anchors (the foundation for position, highlights, notes, bookmarks, stats, recap)

### 8.1 Anchor
```
Anchor { bookId, chapter: int, offset: int }          // offset = UTF-16 code-unit offset in chapter text
Range  { start: Anchor, end: Anchor,
         quote: String?, prefix: String?, suffix: String? }   // ~30 chars context, for robustness
```
- **Fixed-layout (PDF/XPS/CBZ):** `chapter = page index`, `offset` = char offset in page text; plus quads for drawing.
- Quotes are only consulted if the book file hash changed (re-anchoring).

### 8.2 Why this is optimal (proof sketch)
Any annotation system must (1) identify a text span — minimum two integers; (2) decide visibility — O(log n) with a sorted index;
(3) obtain glyph boxes for the visible span — already extracted for selection/search/dictionary, so ~0 marginal cost.
Our scheme: ~12 bytes + optional quote; O(log n) lookup; reuses visible-page text. It is within a small constant of the lower bound.

### 8.3 Efficiency rules
1. Anchors map to scroll offsets through the page-offset table (rule 2; ADR 0009).
2. **Layout cache keyed by signature** `hash(font, size, width, lineSpacing, margins, themeCss)` → per-chapter page-offset table in SQLite. Reopen = zero layout work. **Device-local, never synced.**
3. **Partial hash book identity:** `sha256(size ‖ first 64 KB ‖ last 64 KB)`.
4. Annotations loaded lazily per chapter (`WHERE book_id=? AND chapter=?`, indexed).

---

## 9. Sync — drive-synced folder (ADR 0013)

### 9.1 The synced folder
One folder that a drive client keeps identical on every device: Google Drive for desktop on Windows; on Android the Drive
document provider (SAF) or a folder-sync app that mirrors Drive to a local folder. The app has **no account, no credentials
and no network code**: it reads and writes plain files. The folder is chosen once in Settings (a path on Windows, a SAF tree
on Android). The app database itself is never placed in it (a syncing SQLite file corrupts).

### 9.2 Layout
```
<synced folder>/
  books/<shelf>/...             book files, e.g. books/library, books/poetry. Shared; the app only READS here.
  laptop/                       a device folder, written ONLY by that device (its label is the owner's choice)
    device.json                 deviceId, label, app version, updatedAt
    ops/<seq:09d>.jsonl.gz      this device's op log (machine-read by the other devices)
    notes/<Book>.md             highlights and notes (the existing Markdown export)
    vocab/<word>.md             saved words (the existing Obsidian export)
    recaps/<Book>.md            recaps (the phone writes these)
  phone/                        the same, written only by the phone
```
Every file has exactly one writer, so the drive client cannot produce conflict copies. A file that looks like one
(`ops (1).jsonl.gz`) is ignored.

### 9.3 Merge rules (conflict-free)
| Data | Rule |
|---|---|
| Annotations, vocab, tags, collections | UUID records; add-wins; deletes are tombstones; edits = latest HLC wins |
| Reading progress | latest HLC wins; if another device is further ahead, offer "Jump to p. N?" |
| Reading sessions | append-only union |
| Library removals | tombstone per book (by partial hash); latest HLC wins, so opening the file again brings the book back |
| Settings | per-key latest HLC wins |
| Recaps | latest HLC per book wins |

Timestamps are **Hybrid Logical Clocks** (`physicalMs`, `counter`, `deviceId`). Ops name a book by its partial hash (the
same on every device), never by a device-local id.

### 9.4 Books
- Book files are plain files under `books/`. Every device indexes the folder like any watched root: shelves are its
  subfolders and identity is the partial hash, so one book found twice is one book.
- The app never writes, moves or deletes inside `books/`. Adding and organising files is the owner's job (and the
  orchestrator agent's, §9.6).
- Android copies a book when it is opened (the existing SAF mirror); *Pin shelf for offline* copies a whole shelf now.
  A book listed in `books/` whose file is not on this device yet is **cloud-only**.
- Remove from the library is a tombstone op: every device hides the book; no file is deleted anywhere.

### 9.5 Reading and writing safely
- A device writes an op file under a temporary name and renames it when complete. A reader skips a file that is
  incomplete or fails its checksum (the drive client may still be delivering it) and tries again next cycle. Ops are
  idempotent, so re-reading is harmless.
- A device reads only the **other** device folders and remembers the last `seq` it merged per device. A cycle with
  nothing new costs one directory listing per other device and no file reads.
- A device may replace its **own** old ops with one snapshot file; readers accept either form.
- Triggers: app open, app pause/close, about every 5 min while reading (debounced, skipped when nothing changed), and (on
  Windows) when the watcher sees a new file in another device folder. Fully offline-capable: nothing blocks on the drive.

### 9.6 The orchestrator agent
The owner's Claude agent that lives with the original library (`D:\Books`) may reorganise `books/` and may read
everything in the device folders (Markdown, `device.json`). It must never edit or delete `ops/` or write into another
device's folder.

### 9.7 Not synced
Layout caches, tile caches, covers cache (rebuilt per device), dictionary DB, LLM models, chunk-summary cache (*synced
optional later*), the app database file.

---

## 10. Recap — "Where you left off" (Android only)

- **Engines:** primary **Gemma via LiteRT-LM** (`flutter_gemma` with the `.litertlm` backend), model downloaded in-app on first use.
  Optional: **Gemini Nano via AICore** when the device reports it available. Abstracted behind `RecapEngine`.
- **Pipeline:** extract text from the last recap anchor to the current anchor (never beyond) → chunk ≈1,500 words at
  paragraph boundaries → per-chunk summary (cached forever, keyed by `bookHash, chunkStart, chunkEnd, modelId`) →
  rolling *story so far* → **WHERE YOU LEFT OFF** (~120 words, focus on last 1–2 chunks) + expandable *story so far*.
- **Styles:** *story* (fiction) / *key ideas* bullets (non-fiction); chosen by tag, user-switchable.
- **UX:** "Generate recap" button; progress "chunk 7/23"; cancellable; runs in an Android **foreground service** with notification.
  Option "only last few chapters" to skip the first long catch-up.
- Hidden for books with no text layer (scanned PDFs).
- Recap text syncs; Windows shows it read-only.
- Prompt rules: past tense, no speculation about what comes next, no content beyond the cut-off.

---

## 11. Data model (drift)

All synced tables have: `id TEXT (UUIDv7) PK`, `hlc TEXT`, `deleted INTEGER DEFAULT 0`, `deviceId TEXT`.

```
books(id, partialHash UNIQUE, format, title, author, coverPath, dominantColor, shelfPath,
      addedAt, lastOpenedAt, charCount?, hasTextLayer)
book_files(bookId, localPath, presence[local|cloud|downloading], sizeBytes)        -- device-local
shelves(id, folderPath, displayName, sortOrder)                                    -- device-local, derived
collections(id, name) · collection_books(collectionId, bookId)
tags(id, name) · book_tags(bookId, tagId)
progress(bookId PK, chapter, offset, percent, updatedHlc)
annotations(id, bookId, kind[highlight|note|bookmark], chapter, startOffset, endChapter, endOffset,
            quote, prefix, suffix, note, color, createdAt)
sessions(id, bookId, startedAt, endedAt, activeSeconds, charsRead)
vocab(id, word, bookId?, sentence, definitionSnapshot, createdAt)
recaps(bookId PK, uptoChapter, uptoOffset, whereYouLeftOff, storySoFar, style, modelId, updatedHlc)
chunk_summaries(bookHash, chunkStart, chunkEnd, modelId, summary)                  -- device-local cache
layout_cache(bookId, signature, chapter, pageOffsetsBlob)                          -- device-local
settings(key PK, value, hlc)
sync_state(deviceId, lastSeq, peerCursors JSON)                                    -- device-local
```

---

## 12. Performance budgets (enforced by tests where possible)

| Budget | Target |
|---|---|
| Cold start to library (desktop) | < 1.5 s |
| Open book to first page | < 400 ms (cached layout), < 1.5 s (first open, 1 MB EPUB) |
| Scroll | 60 fps at profile build on S25+; no frame > 32 ms in 30 s scroll test |
| Image/tile cache | ≤ 150 MB desktop, ≤ 100 MB Android |
| Library scan | 1,000 books indexed < 60 s (partial hash, background isolate) |
| Sync no-op | ≤ 1 directory listing per other device, 0 file reads |

---

## 13. Testing strategy

| Layer | Tests |
|---|---|
| `native/libreader` | C test executable over `fixtures/` (open, render, text, search, outline) |
| `domain` | unit + property tests (merge commutativity/idempotence, HLC ordering, anchor maths) |
| `data`, `sync` | unit tests with in-memory drift; sync runs against temp directories with a drive simulator (late and partial files, conflict-copy names, out-of-order arrival) |
| `design_system`, screens | widget + **golden** tests vs approved mockups (`docs/design/mockups/`) |
| Flows | `integration_test` on Windows desktop and Android emulator |
| Perf | budget tests in profile mode |

`scripts/verify.sh` is the single entry point: format check, analyze, tests (fast by default; `--full` adds integration).

---

## 14. Build phases & milestones

| Phase | Scope | Milestone check (owner) |
|---|---|---|
| 0 Setup | repo, workspace, harness, hooks, fixtures, MuPDF builds | **M0:** `scripts/verify.sh` green; hooks proven; MuPDF builds for both platforms |
| 1 Engine | libreader C API, FFI, async tiles, text extraction, tall-page spike | **M1:** a book renders on Windows and Android |
| 2 Design system | tokens, fonts, themes, components, shell, goldens | **M2:** gallery + shell match mockups |
| 3 Reader | tiles, scroll/paged, sheet, TOC, search, position | **M3:** read a real book 30 min |
| 4 Library | indexer, shelves, covers/colour, grid, pull-out, book detail | **M4:** real folders appear as shelves |
| 5 Annotations | anchors, highlights, notes, bookmarks, export | **M5:** highlights survive font changes |
| 6 Vocab | WordNet, popup, vault, underlines, export | **M6** |
| 7 Stats | sessions, remaining time, stats page | **M7** |
| 8 Sync | synced folder, device op logs, merge, books folder, cloud-only | **M8:** laptop ↔ phone round trip through Drive |
| 9 Recap | engine, pipeline, foreground service, UI | **M9:** real recap on S25+ |
| 10 Polish | motion, perf budgets, packaging | **M10:** daily use |
