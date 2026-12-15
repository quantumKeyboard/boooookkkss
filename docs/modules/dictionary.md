# Module: dictionary + vault

**Status:** FINAL (Phase 6; interfaces approved by the owner at kickoff, 2026-12-15; owner decisions: Notes is a section of the Vault, app annotations only, fixed `Books/` + `Vocabulary/` subfolders, flat files migrated; long-press selects and the toolbar offers Look up; the database is hosted as a GitHub Release asset) ·
**Paths:** `packages/dictionary/` (WordNet access, lemmatiser, install/download, builder, Markdown for words: pure Dart + `sqlite3`),
`app/lib/features/dictionary/` (lookup popup, underlines), `app/lib/features/vault/` (Vault screen: Words and Notes),
`app/lib/features/notes/` (the notes folder), plus additions to `domain`, `data` and `annotations` (below) ·
**Depends on:** domain, data, annotations, reader_ffi (chapter text), design_system, reader/annotations (app features)

## Responsibility
1. **Dictionary + thesaurus** — offline WordNet 3.0 (definitions, examples, synonyms, antonyms) with lemmatisation
   ("running" → "run"), queried off the UI isolate. Desktop: bundled with the app. Android: downloaded on first use,
   checksum verified.
2. **Lookup popup** — double-click (desktop) or **Look up** in the selection toolbar (touch; long-press selects the word)
   → definitions + synonyms + **Save to Vault**.
3. **Vocabulary Vault** — saved words as minimal cards (word, definition, synonyms, the sentence it came from, the book),
   each with the anchored range of the word, so it can jump back to the book.
4. **Dotted underlines** — every occurrence of a saved word (any inflected form) in any book is underlined in the teal
   accent, the only teal in the reader.
5. **The notes folder** — one folder, picked once, that holds every Markdown export: `Books/<title>.md` (annotations, Phase 5) and
   `Vocabulary/<word>.md` (Phase 6), with manual export and auto-sync for both.
6. **Notes view** — the Vault's second section lists every highlight, note and bookmark across all books (owner request at M5).

## The WordNet database
Built by `tool/build_wordnet_db.dart` (a thin main over `package:dictionary/builder.dart`) from the Princeton WordNet 3.0
`dict/` files (`data.*`, `index.*`, `*.exc`). The script downloads the official tarball itself
(`https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz`, checksum pinned in the script) or reads a directory given
with `--src`. **The database is never committed**: it is built into a git-ignored path, and the build prints its size,
sha256 and the sha256 of its `.gz`. Only WordNet's `LICENSE` is committed (`packages/dictionary/assets/WORDNET-LICENSE`);
the licence text is also stored in the database's `meta` table, so every copy carries it.

Schema (version 1; sizes measured on the real build (T622): source text 35 MB, database 21.0 MB (22,069,248 bytes), `.gz` 9.5 MB (9,981,287 bytes); 147,306 words, 117,659 synsets):
```sql
meta(key TEXT PRIMARY KEY, value TEXT)            -- schema, wordnet='3.0', built, license (full text), source_sha256
words(id INTEGER PRIMARY KEY, lemma TEXT NOT NULL UNIQUE)         -- lowercase, '_' → ' '
synsets(id INTEGER PRIMARY KEY, pos TEXT NOT NULL, gloss TEXT NOT NULL, examples TEXT)   -- pos: n v a r (satellites → a); examples: '\n'-joined
senses(word_id INT, synset_id INT, rank INT, seq INT, PRIMARY KEY(word_id, synset_id)) WITHOUT ROWID   -- rank: WordNet sense order of this word (most frequent first); seq: the word's position in its synset (synonym order)
antonyms(word_id INT, synset_id INT, ant_word_id INT, ant_synset_id INT)        -- lexical '!' pointers
exceptions(form TEXT, pos TEXT, lemma TEXT, PRIMARY KEY(form, pos, lemma)) WITHOUT ROWID    -- *.exc
```
Synonyms of a sense are the other words of its synset. Hypernyms and the rest of WordNet's graph are not stored (not in V1).

## Install and download
`DictionaryStore` finds the database and, where it is not bundled, downloads it:
1. `<app support>/wordnet/wordnet-3.0.db` if present and its `meta` row is valid → use it.
2. **Windows bundled copy**: `<exe dir>/data/wordnet/wordnet-3.0.db` (put there by the Windows build when the git-ignored
   `app/windows/wordnet/wordnet-3.0.db` exists) → opened in place, read-only.
3. Otherwise `status = notInstalled`. `install()` downloads `wordnet-3.0.db.gz` from `WordNetManifest.url`, streaming to a
   `.part` file with progress, checks the **sha256 of the `.gz`** against `WordNetManifest.sha256`, gunzips to `.db.part`,
   opens it to check `meta`, then renames. A bad checksum or an interrupted download deletes the part file and fails with a
   typed error; nothing half-installed is ever opened. Android uses 1+3; Windows 2 first, then 1+3 as a fallback.
**Building it into the Windows app:** `dart run tool/build_wordnet_db.dart --download --out app/windows/wordnet/wordnet-3.0.db`, then
`flutter build windows` (CMake copies it and WordNet's licence to `data/wordnet/`; without it the build warns and the app downloads).
`WordNetManifest` (url, sha256, size) is a committed Dart constant filled after the owner uploads the `.gz` (OWNER_TODO).

## Public API (contract)
```dart
// packages/dictionary (pure Dart + sqlite3; every query runs in a long-lived worker isolate, never on the caller's)
enum PartOfSpeech { noun, verb, adjective, adverb }                    // stored n v a r

final class Sense {                                  // one WordNet sense
  String lemma;                                      // the lemma it is a sense of ("run" for the verb senses of "running"); proposal 602
  PartOfSpeech pos; String gloss; List<String> examples;
  List<String> synonyms;                             // other words of the synset, WordNet order
  List<String> antonyms;                             // lexical antonyms of this word in this synset
}
final class Entry {
  String word;                                       // the first sense's lemma: the queried form when it is a lemma, else its lemma ("run" for "ran")
  String queried;                                    // what was asked, normalised ("running")
  List<Sense> senses;                                // by lemma (the queried form first), then part of speech (noun, verb, adjective, adverb), then rank
}

abstract interface class Dictionary {
  /// null when the word (or any of its lemmas) is not in WordNet. Normalises first: trim, lower-case, curly → straight
  /// apostrophe, strip leading/trailing punctuation, '_' and runs of white space → one ' '. Lemmatises per part of speech
  /// with WordNet's morphy: the exception list, then the detachment rules (checking the words table); the word itself
  /// counts when it is a lemma. Throws `DictionaryUnavailable` when no database is installed.
  Future<Entry?> lookup(String word);
  /// Lower-case lemma(s) of each word, for [words] in one round trip (underlines): word → lemmas ({} when unknown).
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words);
  Future<void> close();
}

sealed class DictionaryStatus { }                    // notInstalled | downloading(received, total) | ready(path, bundled) | failed(error)
abstract interface class DictionaryStore {
  Future<DictionaryStatus> status();
  Stream<DictionaryStatus> get changes;
  Future<void> install({void Function(int received, int? total)? onProgress});   // download + verify; no-op when ready
  /// The dictionary over the installed database; throws DictionaryUnavailable while notInstalled.
  Future<Dictionary> open();
  Future<void> remove();                             // deletes the downloaded copy (never the bundled one)
}
final class DictionaryUnavailable implements Exception { }
final class DictionaryDownloadFailed implements Exception { String reason; }   // 'checksum', 'network', 'disk'

/// The sentence of [chapterText] that contains [start, end): from the previous sentence end (. ! ? … ; closing quotes
/// kept with it; not after common abbreviations) to the next, trimmed, white space collapsed, capped at 400 code units
/// (cut at the word boundary nearest the word). Pure, property-tested.
String sentenceAround(String chapterText, int start, int end);

/// Words of [text] as (start, end) UTF-16 offsets: runs of letters (any script), with ' ’ and - inside a word.
List<({int start, int end})> wordSpans(String text);

/// Markdown for one saved word (file `Vocabulary/<exportWordFileName>`): frontmatter (word, saved, books, tags: vocabulary),
/// the definitions and synonyms saved with the first card, then one block per card: the sentence as a `>` quote with the
/// word in bold, then `— [[<book note name>]]` and the location. No time-dependent text except the `exported:` stamp.
String renderVocabNote(String lemma, List<VocabExportCard> cards, {required DateTime now});
String exportWordFileName(String lemma);             // "<lemma>.md", made safe like exportFileName
final class VocabExportCard { VocabCard card; String bookNoteName /* basename of Books/<…>.md */; String? bookTitle; String? location; }

// the builder (used by tool/build_wordnet_db.dart and the tests, with a tiny sample in packages/dictionary/test/data)
Future<void> buildWordNetDb({required Directory wordnetDict, required File output, required String licenseText});
```

## domain additions (Phase 6)
```dart
/// What a vault card shows of the dictionary entry at the time it was saved (the card works offline and without the DB).
final class VocabSnapshot { List<VocabSense> senses /* up to 3: pos name, gloss, synonyms (≤ 8) */; toJson/fromJson; }
final class VocabCard {
  String id; String word;          // as it appeared in the book ("Running")
  String lemma;                    // lower-case lemma ("run"), the word lower-cased when WordNet has none
  String? bookId;                  // null: saved from a lookup without a book
  TextRange? range;                // the word's anchored range in its chapter (quote = the word, prefix/suffix as annotations)
  String? sentence;                // sentenceAround(...)
  VocabSnapshot? snapshot;         // null: the word was not in WordNet
  DateTime createdAt;
}
```

## data additions (Phase 6): schema version 3
Migration v2 → v3 (a drift step, generated `schema_v3` test): the `vocab` table gains nullable `lemma`, `chapter`, `startOffset`,
`endOffset`, `prefix`, `suffix`; rows without `lemma` (none exist) read as `lemma = word.toLowerCase()`.
`definitionSnapshot` holds the `VocabSnapshot` JSON; `sentence` stays as is. Settings keys added:
`notes.folder` and `notes.autoSync` (see "The notes folder"). Every write goes through `OpSink`.
```dart
// AppDatabase gains:  VocabRepo get vocab;
abstract interface class VocabRepo {
  /// Adds a card (UUIDv7). The same lemma saved again at the same anchor (or, without an anchor, the same sentence in the
  /// same book) returns the existing card instead of a duplicate.
  Future<VocabCard> add({required String word, required String lemma, String? bookId, TextRange? range, String? sentence, VocabSnapshot? snapshot});
  Future<void> delete(String id);                       // tombstone
  Stream<List<VocabCard>> watchAll();                   // newest first
  Stream<List<VocabCard>> watchBook(String bookId);
  Stream<List<VocabCard>> watchLemma(String lemma);     // one word's cards, oldest first (its note file)
  /// Lower-case lemmas AND the lower-case surface forms of every live card: the underline set. Emits on every change.
  Stream<Set<String>> watchSavedForms();
  Stream<String> get changes;                           // lemma of every card added or deleted, for auto-sync
}
```

## annotations additions (Phase 6) — a FINAL spec, edit allowed by the owner's M5 request
```dart
// AnnotationsRepo gains (no schema change; the existing table has everything):
Stream<List<Annotation>> watchAll();                    // every live annotation of every book, newest (updatedAt) first
```
Export gains subfolders (`Books/`): see "The notes folder". `annotations.exportFolder` / `annotations.autoSync` are
read once as a fallback and copied to the new keys; nothing else of the Phase 5 contract changes.

## The notes folder (app/lib/features/notes)
- One folder, picked once (Windows: `file_selector`; Android: the SAF tree grant of T514). Settings `notes.folder`
  (path or SAF tree URI) and `notes.autoSync`; on first read, a missing key is copied from `annotations.exportFolder` /
  `annotations.autoSync`. Existing users keep their folder and their switch.
- Layout, fixed by the app: `<folder>/Books/<title>.md` (annotations, as Phase 5 wrote them flat) and
  `<folder>/Vocabulary/<word>.md`. Other files and folders in the folder are never read, changed or deleted.
- `ExportTarget` (from T512/T514) gains: `Future<ExportTarget> subfolder(String name)` (creates it), `list()`, `read(name)`,
  `delete(name)`. `DirectoryExportTarget` implements them with `dart:io` on a worker isolate; the Android `SafExport` gets
  `mkdir`, `list`, `read` and `delete` (SAF has no rename-over: unchanged rule for `write`).
- **Migration** (once, when the folder is first used by the new layout; marked by the setting `notes.layoutVersion = 2`):
  for every `*.md` directly in the folder whose frontmatter has a `book_id` of a book in this library, the book's file is
  written into `Books/` first (a normal export), and only after that succeeds the flat file is deleted. A flat file that
  is not ours (no `book_id`, or an unknown one) is left alone. A failure leaves the flat files and is shown once.
- `AnnotationAutoSync` stays as is (debounce 1 s, serial queue, flush on pause/exit, catch-up 5 s after start) and gains a
  sibling for words: a changed lemma rewrites `Vocabulary/<lemma>.md` from `VocabRepo.watchLemma`, or deletes it when its
  last card is gone. One switch covers both; one `exporter` queue serialises all writes.
- Manual export: the Vault's Words section exports every word; the Notes section and the book's sheet export books as in Phase 5.
  The Vault shows the folder (`label`), a **Change folder** action and the **Auto-sync** switch in a footer shared with the
  notes sheet.

## app: lookup popup (features/dictionary)
- Triggers: desktop **double-click** on a word (mouse; counted from pointer events, so single clicks are never delayed), and
  the selection toolbar's **Look up** (shown when the selection is one word of ≤ 40 letters; desktop and touch). A touch
  long-press keeps selecting the word (Phase 5) and then shows the toolbar: **this is a deliberate departure from
  DESIGN §4.5's "long-press → popup"** so highlighting by long-press still works; the popup is one tap away.
- Desktop: a popover card next to the word; touch: the reader sheet (28 px top radius). Reader theme `surface`; **no teal, no
  gradients** in it. Content: the lemma (display serif), the queried form when different ("running → run"), senses grouped by
  part of speech (first 3 shown, "More" for the rest), each with its gloss, example and synonyms; antonyms below; a synonym
  taps to look that word up in place (a back chip returns). **Save to Vault** saves the card with the sentence and the word's
  range; a saved word shows "Saved" with Remove. A word not in WordNet shows "No entry" and can still be saved.
- Not installed (Android first use): the popup says "The dictionary is not on this device yet (about 10 MB)" with **Download**, a progress
  bar, and Retry on failure (checksum error named as such). Lookups wait for it; nothing blocks the UI.
- The lookup runs through `Dictionary.lookup` (worker isolate); the sentence is read with `chapterTextRange` around the
  word (≈ ±600 units) and cut with `sentenceAround`.

## app: dotted underlines (features/dictionary, in `AnnotatedPage`)
- The set comes from `VocabRepo.watchSavedForms()`. For each page text (cached by the page's `PageText`), `wordSpans` over the
  glyph run gives candidate words; one whose lower-case form is in the set is underlined. Other words are lemmatised in one
  batch call to `Dictionary.lemmas` (deduplicated, cached for the session) and underlined when a lemma is in the set. Without the
  database installed only the exact saved forms match.
- Each underlined word is an **anchored range** `(chapter, start)–(chapter, end)` taken from the glyphs, the same mapping as
  highlights (`glyphBoxesIn`), so a font, margin or window change needs no stored geometry; the saved occurrence's range is
  also stored on its card (jump target, re-anchoring with `reanchor` on jump).
- Drawn as a dotted line under the word's boxes in `ReaderTheme.accent` (teal), 1.5 dp, below highlights, above the page.
  Tapping an underlined word opens its popup with Remove available. Matching does nothing until the set is non-empty.
- Budget: underlines add < 5 ms per page to a tile's text pass on a 300-word page (measured in a test), and no frame > 32 ms while scrolling.

## app: Vault (features/vault)
- The Vault screen has a segmented switch **Words | Notes** (design_system `SegmentedControl` or the shell's tab style; no new tab,
  DESIGN §6's tab bar is unchanged).
- **Words**: cards, newest first, a search field (word, definition, sentence, book), chips per book. A card: the word (display
  serif), the first sense (pos, gloss), up to 4 synonyms, the sentence with the word in bold, the book title. Tap → detail
  sheet (all saved senses, **Open in book**, Remove); swipe or the sheet removes. Empty state: ornament + "Look up a word while
  reading and save it here." Book detail's **Vocab from this book ›** row (dim since Phase 5) opens Words filtered to that book.
- **Notes**: every highlight, note and bookmark of every book (`AnnotationsRepo.watchAll`), grouped by book (the book's title,
  newest group first), chips All · Highlights · Notes · Bookmarks, a search field (quote, note, title). Each row = the quote,
  the note, the colour dot and location. **Tap → the reader opens at the anchor** (`readerStartProvider`, as T510).
- Export footer in both sections (see "The notes folder").

## Rules
- No FFI, SQLite or file IO on the UI isolate (`Dictionary` and `DictionaryStore` run in isolates; exports as in Phase 5).
- The WordNet database and any model-sized file stay out of git; WordNet's licence stays with every copy of the data.
- Teal only in vocab underlines (and the size slider). Colours and fonts from design_system.
- Android never opens a downloaded file before its checksum matches.

## Tests
`packages/dictionary`: builder over a small committed sample of WordNet-format files (`test/data/`, a few hundred lines) →
queries; lemmatisation table (running → run, ran → run, mice → mouse, better → good, parties → party, boxes → box, studies →
study; not-in-WordNet → null); normalisation; `sentenceAround` / `wordSpans` property tests (CJK/Thai texts do not crash);
store: install from a local HTTP server (good file, corrupt file → checksum failure and nothing installed, interrupted
download, progress); `renderVocabNote` snapshots. `data`: schema v3 migration test, `VocabRepo` in memory. App: widget tests
(popup states, vault sections, underline painter with the fake `BookDocument`); notes-folder migration on a temp directory;
integration tests on Windows and the emulator (double-click → popup → save → underline → vault → export → file in
`Vocabulary/`; Android downloads from a local server).
