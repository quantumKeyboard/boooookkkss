# Proposal (owner request at M5 acceptance): an app-wide Notes view over one notes folder

**Status:** APPLIED (decided with the owner at the Phase 6 kickoff, 2026-12-15): Notes is a **section of the Vault** (Words | Notes);
app annotations only (no scanning of the folder); fixed `Books/` and `Vocabulary/` subfolders; existing flat `<title>.md`
files are re-exported into `Books/` and then deleted if they carry our `book_id`. Specified in docs/modules/dictionary.md;
the new feature entry (F-VOC-05) is added to features.json by the owner. Tickets 612, 613, 614, 617.
**Phase:** 6 (Vocabulary). The Vault screen it builds already holds "Vocab cards + highlights & notes, with export
actions" (DESIGN §6), and it adds the Obsidian export for vocabulary.

## The request (owner, 2026-12-15)
> Add a notes tab that shows all the notes in the app. The flow is simple: select a folder that might have subfolders.
> Notes are all saved in these subfolders, inside the one single folder.

## What exists after Phase 5
- Annotations (highlights, notes, bookmarks) live in the database, per book. The Notes & highlights sheet lists one
  book's annotations, opened from the reader or the book detail screen.
- Markdown export writes one flat `<title>.md` per book into one export folder. That folder is
  `annotations.exportFolder`: a disk path on Windows, a SAF tree with a write grant on Android. Auto-sync rewrites the
  file about 1 s after a change.
- Nothing lists notes across books yet.

## Proposed shape (for discussion)
1. **One notes folder**, picked once (it replaces today's export folder, and existing settings carry over). The app
   writes into subfolders of it, e.g.
   `<folder>/Books/<title>.md` (today's per-book export) and `<folder>/Vocabulary/...` (Phase 6's vocabulary export).
   Windows: a folder on disk. Android: the same SAF tree grant; T514's `SafExport` gains subfolder creation.
2. **A Notes view** listing every note and highlight across all books, newest first or grouped by book. It has the same
   chips as today's sheet (All · Highlights · Notes · Bookmarks) plus search. Tapping one opens the reader there (the
   `readerStartProvider` path from T510).

## Decisions for the owner at kickoff
- **Where it lives:**
  - (a) a **Notes** section inside the Vault (no navigation change; fits DESIGN §6 as written), or
  - (b) a separate **Notes** destination in the tab bar and sidebar. That changes DESIGN §6's
    "Home · Library · Vault · Stats" (a FINAL contract) and VISUAL_SPEC's tab bar.
- **What a "note" is:**
  - (a) the app's own annotations (from the database, always complete), or
  - (b) also any Markdown file found under the folder's subfolders (notes written in Obsidian), shown read-only or
    editable. (b) means scanning the folder: SAF on Android, possibly a mirror like `SafMirror`.
- **Subfolder layout:** fixed by the app (`Books/`, `Vocabulary/`), or follow the folder's own structure (e.g. one
  subfolder per collection or shelf).
- **Migration:** move existing flat `<title>.md` files into `Books/`, or leave them where they are.
- **Feature entry:** `harness/features.json` may only be extended by the owner. A new feature (e.g. F-VOC-05
  "Notes view across books") with acceptance steps is needed for it to be graded.
- **Contracts touched:** `docs/modules/annotations.md` ("Export"), `data.md` (settings key semantics), DESIGN §6 if
  (b) above.
