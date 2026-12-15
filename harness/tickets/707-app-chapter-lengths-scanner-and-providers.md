---
id: 707
title: "App: chapter lengths scanner and providers"
phase: 7
type: feature
status: in-progress
labels: [app, stats, reader]
milestone: M7
blocked_by: [706]
features: [F-STA-02]
modules: [stats, reader_ffi]
---

# 707 · App: chapter lengths scanner and providers

## Goal
When a book has no complete chapter-length table, scan it in the background on its own document handle, so remaining time works for any book.

## Read first
- docs/modules/stats.md 'ChapterLengthsScanner'
- docs/modules/reader_ffi.md ('No layout at open', `chapterLength`)
- app/lib/features/reader/book_opener.dart, reader_providers.dart

## Tasks
- [ ] `ChapterLengthsScanner`: opens `engine.open(localPath)`, learns the chapter count (a reflowable book lays itself out at the first `chapterLength` call; if `info.chapterCount` is still 0 afterwards call `layout` at 400 x 600 pt like the cover does), loops chapters with a short yield, saves partial every 25 and the full table at the end, resumes from a partial table, closes the document and stops when cancelled.
- [ ] Providers `chapterLengthsProvider(bookId)` (watchComplete) and `scanChapterLengthsProvider(bookId)` started by the reader once its first page is shown; a book without a text layer gets an all-zero complete table.
- [ ] Tests with the fake engine (resume, cancel, no-text book) and one against the real fixtures: P&P and a PDF give a table whose total equals the sum of `chapterTextRange` lengths, and the table is identical after the reader lays the book out at a second font size. Record scan time of P&P and a 300-page PDF in PROGRESS.

## Acceptance
- A full table exists after a book is opened once; two layouts give the same table.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Session recording (708).
