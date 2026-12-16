# Glossary (CONTEXT.md)

Use these words exactly. If a new concept appears, add it here in the same commit.

| Term | Meaning |
|---|---|
| **Book** | One file in the library, identified by its **partial hash**. |
| **Partial hash** | `sha256(size ‖ first 64 KB ‖ last 64 KB)` of the file. Book identity across devices and folders. |
| **Watched root** | A folder the user added to the library (device-local). On Android it is a SAF tree grant, mirrored into app storage. |
| **Mirror** | Android only: the app-private copy of a watched root's files; the indexer scans it and books open from it. |
| **Cover** | A book's JPEG thumbnail file (≤ 400 × 600) in the covers directory, named by partial hash (ADR 0012). |
| **Dominant colour** | The cover's main colour (ARGB), used for the book detail hero. |
| **Shelf** | A folder (any depth) under a watched root. Shown flat. Derived from disk, device-local. |
| **Shelf path** | Folder path relative to the watched root, e.g. `Fiction/Classics`. Synced with the book. |
| **Collection** | A user-curated group of books spanning shelves. Synced. |
| **Tag** | A free label on a book. Synced. |
| **Chapter** | For reflowable books: a spine item / section. For fixed-layout books: a page. |
| **Anchor** | `(bookId, chapter, offset)` — a position in the text, independent of layout. |
| **Chapter text** | The text anchors index (UTF-16): a chapter's drawn characters minus whitespace and soft hyphens, joined by `' '`/`'\n'` taken from a fixed reference layout, so it is the same in every layout. Page glyphs spell it exactly (separators get empty boxes). |
| **Range** | Two anchors + optional quote/prefix/suffix. Used by highlights and notes. |
| **Layout signature** | Hash of everything that changes pagination (font, size, width, spacing, margins, theme CSS). |
| **Layout cache** | Per-chapter page-offset table for one signature. Device-local. |
| **Tile** | A rendered rectangle of a page (≈512 px tall) — the unit of rendering and caching. |
| **Tall page** | Layout mode where one reflowable chapter = one very tall page, used for continuous scroll. |
| **Reader theme** | Colour set for the reading surface only (Ink, OLED, Paper, Sepia, Dusk, Moss). |
| **App chrome** | Everything outside the reading surface; uses the brand palette. |
| **Pull-out** | Library interaction: book eases out after 1.3 s hover/hold. |
| **Pill** | The floating continue-reading bar above the tab bar. |
| **Session** | A continuous reading period; its timer pauses after 2 min without input; a gap of 30 min ends it. One synced row per session. |
| **Active time** | Seconds of a session the timer ran (foreground, input within the last 2 min). |
| **Chars read** | Chapter-text characters the position moved forward in a session, at most 60 per active second. |
| **Standard page** | 1,500 chars of chapter text; the unit of pages per hour (layout-independent). |
| **Reading speed** | Chars per active second over the book's last 10 qualifying sessions (global fallback). |
| **Streak** | Consecutive local days with at least 5 min of active time. |
| **Vault** | Vocabulary cards + highlights & notes screen. |
| **Vocab word** | A word saved to the Vault with its sentence and book. Underlined (dotted) in all books. |
| **Recap** | The LLM-generated *Where you left off* + *Story so far* for a book. |
| **Chunk summary** | Cached LLM summary of ~1,500 words of text. Never recomputed. |
| **HLC** | Hybrid logical clock timestamp used for sync ordering. |
| **Synced folder** | The folder a drive client (Google Drive) keeps identical on every device: `books/` plus one device folder per device (DESIGN §9). |
| **Device folder** | `laptop/`, `phone/`: written only by that device; holds its op log and Markdown exports. |
| **Op log** | Append-only per-device files of changes in the device folder (`<device>/ops/`). |
| **Snapshot** | A device's own old ops compacted into one file. |
| **Cloud-only** | A book listed in the synced `books/` folder (or known from another device) whose file is not on this device yet. |
| **Remove from library** | Hide a book on every device (a synced tombstone). Never deletes a file. |
| **Milestone** | End of a phase; the owner reviews. The loop stops here. |
| **Ticket** | One unit of work, one agent session. Lives in `harness/tickets/`. |
| **Feature** | One user-visible capability in `harness/features.json` with a `passes` flag. |
